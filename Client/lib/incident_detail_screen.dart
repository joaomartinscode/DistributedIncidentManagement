import 'package:client/incident.dart';
import 'package:client/incident_form_screen.dart';
import 'package:client/incident_service.dart';
import 'package:client/ui_helpers.dart';
import 'package:material_ui/material_ui.dart';

class IncidentDetailScreen extends StatefulWidget {
  final IncidentService service;
  final int incidentId;

  const IncidentDetailScreen(this.service, this.incidentId, [Key? key])
      : super(key: key);

  @override
  State<IncidentDetailScreen> createState() => _IncidentDetailScreenState();
}

class _IncidentDetailScreenState extends State<IncidentDetailScreen> {
  final TextEditingController assigneeController = TextEditingController();
  late Future<Incident> incidentFuture;
  bool processing = false;

  @override
  void initState() {
    super.initState();
    incidentFuture = widget.service.getIncident(widget.incidentId);
  }

  void refreshIncident() {
    setState(() {
      incidentFuture = widget.service.getIncident(widget.incidentId);
    });
  }

  Future<void> editIncident(Incident incident) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => IncidentFormScreen(widget.service, incident),
      ),
    );

    if (updated == true && mounted) {
      refreshIncident();
      showMessage(context, 'Incident updated.');
    }
  }

  Future<void> updateIncident(
    Map<String, dynamic> fields,
    String successMessage,
  ) async {
    setState(() {
      processing = true;
    });

    try {
      await widget.service.patchIncident(widget.incidentId, fields);
      if (!mounted) return;
      assigneeController.clear();
      refreshIncident();
      showMessage(context, successMessage);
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

  Future<void> assignAndOrStart(Incident incident) async {
    final name = assigneeController.text.trim();
    if (name.isEmpty) {
      showMessage(context, 'Enter a responsible person name.');
      return;
    }

    if (incident.status == 'open') {
      await updateIncident(
        {'assignee': name, 'status': 'processing'},
        'Assigned and started processing.',
      );
    } else {
      await updateIncident({'assignee': name}, 'Assignee updated.');
    }
  }

  Future<void> deleteIncident() async {
    setState(() {
      processing = true;
    });

    try {
      await widget.service.deleteIncident(widget.incidentId);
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
    return Scaffold(
      appBar: AppBar(
        title: Text('Incident #${widget.incidentId}'),
        actions: [
          IconButton(
            onPressed: processing ? null : refreshIncident,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<Incident>(
        future: incidentFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    getErrorMessage(snapshot.error!),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: refreshIncident,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final incident = snapshot.data!;

          return Padding(
            padding: const EdgeInsets.all(16),
            child: ListView(
              children: [
                Text(
                  incident.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(incident.description),
                const SizedBox(height: 16),
                Text('Category: ${incident.category}'),
                Text('Priority: ${incident.priority}'),
                Text('Status: ${incident.status}'),
                Text('Assignee: ${incident.assignee ?? "Unassigned"}'),
                Text('Created at: ${incident.createdAt}'),
                const SizedBox(height: 20),
                if (incident.status != 'completed')
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: assigneeController,
                          enabled: !processing,
                          decoration: const InputDecoration(
                            labelText: 'Responsible person',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: processing
                            ? null
                            : () => assignAndOrStart(incident),
                        child: Text(
                          incident.status == 'open'
                              ? 'Assign & Start'
                              : 'Change Assignee',
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: processing ? null : () => editIncident(incident),
                      child: const Text('Edit Data'),
                    ),
                    if (incident.status == 'open' && incident.assignee != null)
                      ElevatedButton(
                        onPressed: processing
                            ? null
                            : () => updateIncident(
                                  {'status': 'processing'},
                                  'Status changed to processing.',
                                ),
                        child: const Text('Start Processing'),
                      ),
                    if (incident.status == 'processing')
                      ElevatedButton(
                        onPressed: processing
                            ? null
                            : () => updateIncident(
                                  {'status': 'completed'},
                                  'Incident completed.',
                                ),
                        child: const Text('Complete'),
                      ),
                    if (incident.status == 'completed')
                      ElevatedButton(
                        onPressed: processing
                            ? null
                            : () => updateIncident(
                                  {'status': 'open'},
                                  'Incident reopened.',
                                ),
                        child: const Text('Reopen'),
                      ),
                    ElevatedButton(
                      onPressed: processing ? null : deleteIncident,
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    assigneeController.dispose();
    super.dispose();
  }
}
