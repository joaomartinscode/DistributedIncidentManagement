import 'package:material_ui/material_ui.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}

Widget buildError(String message, void Function() onRetry) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: onRetry,
          child: const Text('Retry'),
        ),
      ],
    ),
  );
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
