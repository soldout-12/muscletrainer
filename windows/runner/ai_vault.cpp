#include "ai_vault.h"

#include <windows.h>
#include <dpapi.h>
#include <shlobj.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <string>
#include <vector>

namespace {
using Value = flutter::EncodableValue;
constexpr DWORD kMaxBytes = 1024 * 1024;
constexpr DWORD kMaxSealedBytes = kMaxBytes + 64 * 1024;

bool VaultPath(std::wstring* path) {
  PWSTR folder = nullptr;
  const HRESULT status =
      SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &folder);
  if (SUCCEEDED(status)) {
    *path = std::wstring(folder) + L"\\com.hiroshi.muscletrainer";
  }
  CoTaskMemFree(folder);
  if (FAILED(status) || (!CreateDirectoryW(path->c_str(), nullptr) &&
                         GetLastError() != ERROR_ALREADY_EXISTS)) {
    return false;
  }
  path->append(L"\\ai.v1");
  return true;
}

bool RemoveIfPresent(const std::wstring& path) {
  return DeleteFileW(path.c_str()) || GetLastError() == ERROR_FILE_NOT_FOUND;
}

bool WriteSealed(const std::wstring& path, const DATA_BLOB& sealed) {
  // Only ciphertext reaches the temporary file. Keep the old version on error.
  const auto tmp = path + L".tmp";
  if (!RemoveIfPresent(tmp)) return false;
  HANDLE file = CreateFileW(tmp.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW,
                            FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return false;
  DWORD written = 0;
  const bool ok = WriteFile(file, sealed.pbData, sealed.cbData, &written,
                            nullptr) &&
                  written == sealed.cbData && FlushFileBuffers(file);
  CloseHandle(file);
  if (ok && MoveFileExW(tmp.c_str(), path.c_str(),
                        MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) {
    return true;
  }
  DeleteFileW(tmp.c_str());
  return false;
}

bool WriteVault(const std::wstring& path, const std::string& value) {
  if (value.empty() || value.size() > kMaxBytes) return false;
  DATA_BLOB input{static_cast<DWORD>(value.size()),
                  reinterpret_cast<BYTE*>(const_cast<char*>(value.data()))};
  DATA_BLOB sealed{};
  // DPAPI defaults to the current user. Never use CRYPTPROTECT_LOCAL_MACHINE.
  if (!CryptProtectData(&input, nullptr, nullptr, nullptr, nullptr,
                        CRYPTPROTECT_UI_FORBIDDEN, &sealed)) {
    return false;
  }
  const bool ok = sealed.cbData <= kMaxSealedBytes && WriteSealed(path, sealed);
  LocalFree(sealed.pbData);
  return ok;
}

bool ReadVault(const std::wstring& path, Value* value) {
  HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) {
    // An absent file maps to null. Corrupt or inaccessible data is an error.
    return GetLastError() == ERROR_FILE_NOT_FOUND;
  }
  LARGE_INTEGER size{};
  if (!GetFileSizeEx(file, &size) || size.QuadPart <= 0 ||
      size.QuadPart > kMaxSealedBytes) {
    CloseHandle(file);
    return false;
  }
  const auto count = static_cast<DWORD>(size.QuadPart);
  std::vector<BYTE> bytes(count);
  DWORD received = 0;
  const bool ok = ReadFile(file, bytes.data(), count, &received, nullptr) &&
                  received == count;
  CloseHandle(file);
  if (!ok) return false;
  DATA_BLOB input{count, bytes.data()};
  DATA_BLOB plain{};
  if (!CryptUnprotectData(&input, nullptr, nullptr, nullptr, nullptr,
                          CRYPTPROTECT_UI_FORBIDDEN, &plain)) {
    return false;
  }
  const bool valid = plain.cbData > 0 && plain.cbData <= kMaxBytes;
  if (valid) {
    *value = Value(std::string(reinterpret_cast<const char*>(plain.pbData),
                               plain.cbData));
  }
  SecureZeroMemory(plain.pbData, plain.cbData);
  LocalFree(plain.pbData);
  return valid;
}
}  // namespace

void RegisterAiVault(flutter::BinaryMessenger* messenger) {
  flutter::MethodChannel<Value> channel(
      messenger, "com.hiroshi.muscletrainer/aiVault",
      &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler([](const auto& call, auto result) {
    std::wstring path;
    if (!VaultPath(&path)) {
      result->Error("VAULT_ERROR", "Secure storage unavailable");
      return;
    }
    Value response;
    bool ok = false;
    if (call.method_name() == "read") {
      ok = ReadVault(path, &response);
    } else if (call.method_name() == "write") {
      const auto* text = call.arguments()
                             ? std::get_if<std::string>(call.arguments())
                             : nullptr;
      ok = text && WriteVault(path, *text);
    } else if (call.method_name() == "clear") {
      ok = RemoveIfPresent(path + L".tmp") && RemoveIfPresent(path);
    } else {
      result->NotImplemented();
      return;
    }
    if (ok) {
      result->Success(response);
    } else {
      result->Error("VAULT_ERROR", "Secure storage unavailable");
    }
  });
}
