import 'package:client/incident.dart';
import 'package:client/incident_detail_screen.dart';
import 'package:client/incident_form_screen.dart';
import 'package:client/incident_service.dart';
import 'package:client/ui_helpers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Incident Management',
      debugShowCheckedModeBanner: false,
      home: const IncidentScreen(),
    );
  }
}

class IncidentScreen extends StatefulWidget {
  const IncidentScreen({super.key});

  @override
  State<IncidentScreen> createState() => _IncidentScreenState();
}

class _IncidentScreenState extends State<IncidentScreen> {
  final IncidentService service = IncidentService();

  bool processing = false;
  String? selectedStatus;
  String? selectedPriority;
  String? selectedCategory;

  int totalCount = 0;
  int openCount = 0;
  int processingCount = 0;
  int completedCount = 0;

  late Future<List<Incident>> incidentsFuture;

  @override
  void initState() {
    super.initState();
    incidentsFuture = loadIncidents();
  }

  Future<List<Incident>> loadIncidents() async {
    final all = await service.getIncidents();
    totalCount = all.length;
    openCount = all.where((i) => i.status == 'open').length;
    processingCount = all.where((i) => i.status == 'processing').length;
    completedCount = all.where((i) => i.status == 'completed').length;

    if (selectedStatus == null &&
        selectedPriority == null &&
        selectedCategory == null) {
      return all;
    }

    return service.getIncidents(
      selectedStatus,
      selectedPriority,
      selectedCategory,
    );
  }

  void refreshIncidents() {
    setState(() {
      incidentsFuture = loadIncidents();
    });
  }

  Future<void> openCreateScreen() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => IncidentFormScreen(service),
      ),
    );

    if (created == true && mounted) {
      refreshIncidents();
      showMessage(context, 'Incident created successfully.');
    }
  }

  Future<void> openDetailsScreen(int incidentId) async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => IncidentDetailScreen(service, incidentId),
      ),
    );

    if (!mounted) return;
    refreshIncidents();

    if (deleted == true) {
      showMessage(context, 'Incident deleted.');
    }
  }

  Future<void> deleteIncident(Incident incident) async {
    setState(() {
      processing = true;
    });

    try {
      await service.deleteIncident(incident.id);
      if (!mounted) return;
      refreshIncidents();
      showMessage(context, 'Incident deleted.');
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
        title: const Text('Incident Management'),
        actions: [
          IconButton(
            onPressed: processing ? null : refreshIncidents,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: processing ? null : openCreateScreen,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<Incident>>(
        future: incidentsFuture,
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
                    onPressed: refreshIncidents,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final incidents = snapshot.data!;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Total: $totalCount  |  '
                  'Open: $openCount  |  '
                  'Processing: $processingCount  |  '
                  'Completed: $completedCount',
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: buildDropdown(
                        selectedStatus,
                        incidentStatuses,
                        processing
                            ? null
                            : (value) {
                                selectedStatus = value;
                                refreshIncidents();
                              },
                        'All status',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: buildDropdown(
                        selectedPriority,
                        incidentPriorities,
                        processing
                            ? null
                            : (value) {
                                selectedPriority = value;
                                refreshIncidents();
                              },
                        'All priority',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: buildDropdown(
                        selectedCategory,
                        incidentCategories,
                        processing
                            ? null
                            : (value) {
                                selectedCategory = value;
                                refreshIncidents();
                              },
                        'All category',
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: incidents.isEmpty
                    ? const Center(child: Text('No incidents found.'))
                    : ListView.builder(
                        itemCount: incidents.length,
                        itemBuilder: (context, index) {
                          final incident = incidents[index];
                          return ListTile(
                            title: Text(
                              '#${incident.id} ${incident.title}',
                            ),
                            subtitle: Text(
                              '${incident.category} | '
                              '${incident.priority} | '
                              '${incident.status} | '
                              '${incident.assignee ?? "Unassigned"}',
                            ),
                            onTap: processing
                                ? null
                                : () => openDetailsScreen(incident.id),
                            trailing: IconButton(
                              onPressed: processing
                                  ? null
                                  : () => deleteIncident(incident),
                              icon: const Icon(Icons.delete),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
