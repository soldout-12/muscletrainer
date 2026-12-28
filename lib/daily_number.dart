import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'nutrition.dart';
import 'store.dart';

class DailyNumber extends StatelessWidget {
  final String id, field, label, unit;
  const DailyNumber(this.id, this.field, this.label, this.unit, {super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    final value = store.day(id).values[field];
    return TextFormField(
      key: ValueKey('$id-$field'),
      initialValue: value == null ? '' : amount(value),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        TextInputFormatter.withFunction((old, next) {
          final text = next.text.replaceAll('。', '.');
          if (!RegExp(r'^\d{0,4}(?:\.\d{0,2})?$').hasMatch(text)) return old;
          if (field == 'minutes' && (parseIntake(text) ?? 0) > 144000) {
            return old;
          }
          return next.copyWith(text: text);
        }),
      ],
      onChanged: (text) => store.intake(id, field, parseIntake(text)),
      decoration: InputDecoration(
        labelText: '$label（选填）',
        suffixText: unit,
        filled: true,
        prefixIcon: Icon(
          field == 'weight'
              ? Icons.monitor_weight_outlined
              : Icons.schedule_outlined,
        ),
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xffdfe6f1)),
        ),
      ),
    );
  }
}
