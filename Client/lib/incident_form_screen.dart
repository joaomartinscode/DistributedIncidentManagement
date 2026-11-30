import 'package:client/incident.dart';
import 'package:client/incident_service.dart';
import 'package:client/ui_helpers.dart';
import 'package:material_ui/material_ui.dart';

class IncidentFormScreen extends StatefulWidget {
  final IncidentService service;
  final Incident? existing;

  const IncidentFormScreen(this.service, [this.existing, Key? key])
      : super(key: key);

  @override
  State<IncidentFormScreen> createState() => _IncidentFormScreenState();
}

class _IncidentFormScreenState extends State<IncidentFormScreen> {
  late TextEditingController titleController;
  late TextEditingController descriptionController;
  late String category;
  late String priority;
  bool processing = false;

  @override
  void initState() {
    super.initState();
    titleController =
        TextEditingController(text: widget.existing?.title ?? '');
    descriptionController =
        TextEditingController(text: widget.existing?.description ?? '');
    category = widget.existing?.category ?? incidentCategories.first;
    priority = widget.existing?.priority ?? incidentPriorities.first;
  }

  Future<void> saveIncident() async {
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();

    if (title.isEmpty || description.isEmpty) {
      showMessage(context, 'Enter the title and description.');
      return;
    }

    setState(() {
      processing = true;
    });

    try {
      if (widget.existing == null) {
        await widget.service.createIncident(
          title,
          description,
          category,
          priority,
        );
      } else {
        await widget.service.replaceIncident(
          widget.existing!.id,
          title,
          description,
          category,
          priority,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      showMessage(context, getErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          processing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Incident' : 'New Incident'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextField(
              controller: titleController,
              enabled: !processing,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descriptionController,
              enabled: !processing,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Category: '),
                const SizedBox(width: 8),
                Expanded(
                  child: buildDropdown(
                    category,
                    incidentCategories,
                    processing
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() {
                                category = value;
                              });
                            }
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Priority: '),
                const SizedBox(width: 8),
                Expanded(
                  child: buildDropdown(
                    priority,
                    incidentPriorities,
                    processing
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() {
                                priority = value;
                              });
                            }
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: processing ? null : saveIncident,
              child: Text(processing ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }
}
