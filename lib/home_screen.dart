import 'dart:async';
import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;
import 'notification_service.dart';

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  TimeOfDay _selectedTime = const TimeOfDay(hour: 7, minute: 0);
  final List<String> _selectedDays = [];
  final List<Map<String, dynamic>> _scheduledNotifications = [];

  bool _isEditing = false;
  int? _editingIndex;
  int? _editingBaseId;

  final List<String> _days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final now = tz.TZDateTime.now(tz.local);
      setState(() {
        _selectedTime = TimeOfDay(hour: now.hour, minute: now.minute);
      });
      print("⏰ Current Local Time: $now (${_selectedTime.format(context)})");
    });
  }

  void _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (time != null) setState(() => _selectedTime = time);
  }

  void _toggleDay(String day) {
    setState(() {
      if (_selectedDays.contains(day)) {
        _selectedDays.remove(day);
      } else {
        _selectedDays.add(day);
      }
    });
  }

  TimeOfDay _parseTimeOfDay(String formatted) {
    final parts = formatted.split(":");
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1].split(" ")[0]);
    final isPM = formatted.toLowerCase().contains("pm");
    return TimeOfDay(hour: (isPM && hour < 12) ? hour + 12 : hour, minute: minute);
  }

  Future<void> _scheduleNotification() async {
    if (_titleController.text.isEmpty || _bodyController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter title and body")),
      );
      return;
    }

    final weekdayMap = {
      "Mon": DateTime.monday,
      "Tue": DateTime.tuesday,
      "Wed": DateTime.wednesday,
      "Thu": DateTime.thursday,
      "Fri": DateTime.friday,
      "Sat": DateTime.saturday,
      "Sun": DateTime.sunday,
    };
    final selectedNumbers = _selectedDays.map((d) => weekdayMap[d]!).toList();

    final baseId = _isEditing && _editingBaseId != null
        ? _editingBaseId!
        : DateTime.now().millisecondsSinceEpoch.remainder(100000);

    final entry = {
      "title": _titleController.text,
      "body": _bodyController.text,
      "time": _selectedTime.format(context),
      "days": List.from(_selectedDays),
      "enabled": true,
      "baseId": baseId,
    };

    if (_isEditing && _editingIndex != null) {
      await NotificationService.cancelGroup(baseId);
      setState(() {
        _scheduledNotifications[_editingIndex!] = entry;
        _isEditing = false;
        _editingIndex = null;
        _editingBaseId = null;
      });
    } else {
      setState(() => _scheduledNotifications.add(entry));
    }

    if (selectedNumbers.isNotEmpty) {
      await NotificationService.scheduleForSelectedDays(
        selectedDays: selectedNumbers,
        hour: _selectedTime.hour,
        minute: _selectedTime.minute,
        title: _titleController.text,
        body: _bodyController.text,
        baseId: baseId,
      );
    } else {
      await NotificationService.scheduleNotification();
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isEditing
              ? "Updated notification at ${_selectedTime.format(context)}"
              : "Scheduled for ${_selectedDays.isEmpty ? 'Once' : _selectedDays.join(', ')} at ${_selectedTime.format(context)}",
        ),
      ),
    );

    _titleController.clear();
    _bodyController.clear();
    _selectedDays.clear();
  }

  Widget _buildDaySelector() {
    return Wrap(
      spacing: 8,
      children: _days.map((day) {
        final selected = _selectedDays.contains(day);
        return FilterChip(
          label: Text(day),
          selected: selected,
          onSelected: (_) => _toggleDay(day),
          selectedColor: Colors.deepPurple,
          labelStyle: TextStyle(
            color: selected ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildScheduledCard(Map<String, dynamic> notification, int index) {
    final baseId = notification['baseId'] ?? (index + 10);
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        title: Text(notification['title'],
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          "${notification['body']}\n${notification['days'].isEmpty ? 'Once' : notification['days'].join(', ')} • ${notification['time']}",
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: notification['enabled'],
              onChanged: (value) async {
                if (notification['enabled'] == value) return;
                setState(() => notification['enabled'] = value);

                final weekdayMap = {
                  "Mon": DateTime.monday,
                  "Tue": DateTime.tuesday,
                  "Wed": DateTime.wednesday,
                  "Thu": DateTime.thursday,
                  "Fri": DateTime.friday,
                  "Sat": DateTime.saturday,
                  "Sun": DateTime.sunday,
                };
                final selectedNumbers = notification['days']
                    .map<int>((d) => weekdayMap[d]!)
                    .toList();

                if (!value) {
                  await NotificationService.cancelGroup(baseId);
                  print("🛑 Notification group $baseId turned off manually");
                } else {
                  await NotificationService.rescheduleNotification(
                    id: baseId,
                    selectedDays: selectedNumbers,
                    hour: _selectedTime.hour,
                    minute: _selectedTime.minute,
                    title: notification['title'],
                    body: notification['body'],
                  );
                  print("✅ Notification group $baseId re-enabled");
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.blueAccent),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                  _editingIndex = index;
                  _editingBaseId = baseId;
                  _titleController.text = notification['title'];
                  _bodyController.text = notification['body'];
                  _selectedDays
                    ..clear()
                    ..addAll(List<String>.from(notification['days']));
                  _selectedTime = _parseTimeOfDay(notification['time']);
                });
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.redAccent),
              onPressed: () async {
                await NotificationService.cancelGroup(baseId);
                setState(() => _scheduledNotifications.removeAt(index));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Column(
      children: [
        const SizedBox(height: 20),
        const Divider(),
        const Text("Quick Test Tools",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.notifications_active),
              label: const Text("Instant"),
              onPressed: () {
                NotificationService.showInstantNotification(
                  title: "Instant Notification",
                  body: "Triggered instantly!",
                );
              },
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.schedule),
              label: const Text("3s Delay"),
              onPressed: () {
                NotificationService.scheduleNotification();
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          icon: const Icon(Icons.access_time),
          label: const Text("Get Local Time"),
          onPressed: () {
            final time = NotificationService.getLocalTime();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("Local Time: $time")),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Smart Notification Scheduler")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            ElevatedButton(
              onPressed: () {
                final now = tz.TZDateTime.now(tz.local);
                print("🕒 Local Timezone: ${tz.local.name}");
                print("🕒 Current TZ Time: $now");
                print("🕒 Selected Time: ${_selectedTime.format(context)}");
              },
              child: const Text("Check Current Local Time"),
            ),
            if (_isEditing)
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Center(
                    child: Text("Editing existing notification...",
                        style: TextStyle(fontWeight: FontWeight.bold))),
              ),
            Card(
              elevation: 4,
              shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Select Time",
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_selectedTime.format(context),
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w600)),
                        ElevatedButton(
                            onPressed: _pickTime, child: const Text("Change")),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text("Repeat On",
                style:
                TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            _buildDaySelector(),
            const SizedBox(height: 20),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: "Notification Title",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _bodyController,
              decoration: const InputDecoration(
                labelText: "Notification Body",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              icon: Icon(_isEditing ? Icons.update : Icons.alarm_add),
              label: Text(_isEditing
                  ? "Update Notification"
                  : "Schedule Notification"),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              onPressed: _scheduleNotification,
            ),
            _buildQuickActions(),
            const SizedBox(height: 30),
            const Divider(),
            const Text("Scheduled Notifications",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (_scheduledNotifications.isEmpty)
              const Center(child: Text("No notifications scheduled yet.")),
            ..._scheduledNotifications
                .asMap()
                .entries
                .map((entry) => _buildScheduledCard(entry.value, entry.key)),
          ],
        ),
      ),
    );
  }
}
