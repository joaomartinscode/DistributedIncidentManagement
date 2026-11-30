import 'package:material_ui/material_ui.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}

Widget buildDropdown(
  String? value,
  List<String> options,
  void Function(String?)? onChanged, [
  String? allLabel,
]) {
  final items = <DropdownMenuItem<String>>[];

  if (allLabel != null) {
    items.add(
      DropdownMenuItem<String>(
        value: null,
        child: Text(allLabel),
      ),
    );
  }

  for (final option in options) {
    items.add(
      DropdownMenuItem<String>(
        value: option,
        child: Text(option),
      ),
    );
  }

  return DropdownButton<String>(
    isExpanded: true,
    value: value,
    items: items,
    onChanged: onChanged,
  );
}
