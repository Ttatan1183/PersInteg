import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/calendar_scheduling.dart';
import '../../data/calendar_reminder_scheduler.dart';
import '../../domain/calendar_event.dart';
import '../../domain/calendar_recurrence.dart';
import '../calendar_controller.dart';

enum _ConflictChoice { cancel, saveAnyway, useSuggestion }

class CalendarEventEditorScreen extends ConsumerStatefulWidget {
  final CalendarEvent? existingEvent;
  final DateTime? initialDate;

  const CalendarEventEditorScreen({
    super.key,
    this.existingEvent,
    this.initialDate,
  });

  @override
  ConsumerState<CalendarEventEditorScreen> createState() =>
      _CalendarEventEditorScreenState();
}

class _CalendarEventEditorScreenState
    extends ConsumerState<CalendarEventEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _locationController;
  late final TextEditingController _guestsController;
  late final TextEditingController _recurrenceIntervalController;
  late DateTime _startAt;
  late DateTime _endAt;
  int? _reminderMinutesBefore;
  String _recurrenceFrequency = CalendarRecurrence.noRepeat;
  String _recurrenceUnit = CalendarRecurrence.days;
  DateTime? _recurrenceUntil;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final event = widget.existingEvent;
    final initialStart = event?.startAt.toLocal() ?? _defaultStart();
    _startAt = initialStart;
    _endAt =
        event?.endAt.toLocal() ?? initialStart.add(const Duration(hours: 1));
    _titleController = TextEditingController(text: event?.title ?? '');
    _descriptionController = TextEditingController(
      text: event?.description ?? '',
    );
    _locationController = TextEditingController(text: event?.location ?? '');
    _guestsController = TextEditingController(
      text: event?.guests.join(', ') ?? '',
    );
    _recurrenceIntervalController = TextEditingController(
      text: '${event?.recurrenceInterval ?? 2}',
    );
    _reminderMinutesBefore = event?.reminderMinutesBefore;
    _recurrenceFrequency =
        event?.recurrenceFrequency ?? CalendarRecurrence.noRepeat;
    _recurrenceUnit = event?.recurrenceUnit ?? CalendarRecurrence.days;
    final recurrenceUntil = event?.recurrenceUntil;
    _recurrenceUntil = recurrenceUntil == null
        ? null
        : DateTime(
            recurrenceUntil.year,
            recurrenceUntil.month,
            recurrenceUntil.day,
          );
  }

  DateTime _defaultStart() {
    final now = DateTime.now();
    final selectedDate = widget.initialDate;
    if (selectedDate != null &&
        (selectedDate.year != now.year ||
            selectedDate.month != now.month ||
            selectedDate.day != now.day)) {
      return DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        9,
      );
    }

    final date = selectedDate ?? now;
    final nextHalfHour = ((now.minute + 29) ~/ 30) * 30;
    return DateTime(date.year, date.month, date.day, now.hour, nextHalfHour);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _guestsController.dispose();
    _recurrenceIntervalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.existingEvent;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(event == null ? 'Nuevo evento' : 'Editar evento'),
        actions: [
          IconButton(
            tooltip: 'Guardar evento',
            onPressed: _isSaving ? null : _saveEvent,
            icon: const Icon(Icons.check, color: AppColors.calendar),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              TextFormField(
                controller: _titleController,
                autofocus: event == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Título *',
                  prefixIcon: Icon(Icons.title),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Escribe un título para el evento.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Descripción',
                  prefixIcon: Icon(Icons.notes_outlined),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Ubicación',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _guestsController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Invitados',
                  hintText: 'Correos separados por coma',
                  prefixIcon: Icon(Icons.people_outline),
                ),
              ),
              const SizedBox(height: 16),
              _buildDateTimeTile(
                label: 'Inicio',
                value: _startAt,
                onTap: () => _selectDateTime(isStart: true),
              ),
              _buildDateTimeTile(
                label: 'Fin',
                value: _endAt,
                onTap: () => _selectDateTime(isStart: false),
              ),
              if (!_startAt.isBefore(_endAt))
                const Padding(
                  padding: EdgeInsets.only(left: 16, bottom: 8),
                  child: Text(
                    'La hora de fin debe ser posterior al inicio.',
                    style: TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _recurrenceFrequency,
                decoration: const InputDecoration(
                  labelText: 'Repetir',
                  prefixIcon: Icon(Icons.repeat),
                ),
                items: const [
                  DropdownMenuItem(
                    value: CalendarRecurrence.noRepeat,
                    child: Text('No se repite'),
                  ),
                  DropdownMenuItem(
                    value: CalendarRecurrence.daily,
                    child: Text('Diariamente'),
                  ),
                  DropdownMenuItem(
                    value: CalendarRecurrence.weekly,
                    child: Text('Semanalmente'),
                  ),
                  DropdownMenuItem(
                    value: CalendarRecurrence.monthly,
                    child: Text('Mensualmente'),
                  ),
                  DropdownMenuItem(
                    value: CalendarRecurrence.custom,
                    child: Text('Personalizada'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _recurrenceFrequency = value;
                      if (value == CalendarRecurrence.daily) {
                        _recurrenceUnit = CalendarRecurrence.days;
                      } else if (value == CalendarRecurrence.weekly) {
                        _recurrenceUnit = CalendarRecurrence.weeks;
                      } else if (value == CalendarRecurrence.monthly) {
                        _recurrenceUnit = CalendarRecurrence.months;
                      }
                    });
                  }
                },
              ),
              if (_recurrenceFrequency == CalendarRecurrence.custom) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _recurrenceIntervalController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Cada',
                          suffixText: 'intervalos',
                        ),
                        validator: (value) {
                          final interval = int.tryParse(value ?? '');
                          return interval == null || interval < 1
                              ? 'Usa un número mayor que cero.'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _recurrenceUnit,
                        decoration: const InputDecoration(labelText: 'Unidad'),
                        items: const [
                          DropdownMenuItem(
                            value: CalendarRecurrence.days,
                            child: Text('Días'),
                          ),
                          DropdownMenuItem(
                            value: CalendarRecurrence.weeks,
                            child: Text('Semanas'),
                          ),
                          DropdownMenuItem(
                            value: CalendarRecurrence.months,
                            child: Text('Meses'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _recurrenceUnit = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
              if (_recurrenceFrequency != CalendarRecurrence.noRepeat)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  leading: const Icon(Icons.event_repeat),
                  title: const Text('Finaliza'),
                  subtitle: Text(
                    _recurrenceUntil == null
                        ? 'Nunca'
                        : _formatDate(_recurrenceUntil!),
                  ),
                  trailing: _recurrenceUntil == null
                      ? const Icon(Icons.calendar_today_outlined, size: 20)
                      : IconButton(
                          tooltip: 'Quitar fecha final',
                          onPressed: () =>
                              setState(() => _recurrenceUntil = null),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                  onTap: _selectRecurrenceEnd,
                ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int?>(
                initialValue: _reminderMinutesBefore,
                decoration: const InputDecoration(
                  labelText: 'Recordatorio',
                  prefixIcon: Icon(Icons.notifications_none),
                ),
                items: const [
                  DropdownMenuItem<int?>(value: null, child: Text('Ninguno')),
                  DropdownMenuItem<int?>(
                    value: 5,
                    child: Text('5 minutos antes'),
                  ),
                  DropdownMenuItem<int?>(
                    value: 10,
                    child: Text('10 minutos antes'),
                  ),
                  DropdownMenuItem<int?>(
                    value: 15,
                    child: Text('15 minutos antes'),
                  ),
                  DropdownMenuItem<int?>(
                    value: 30,
                    child: Text('30 minutos antes'),
                  ),
                  DropdownMenuItem<int?>(
                    value: 60,
                    child: Text('1 hora antes'),
                  ),
                  DropdownMenuItem<int?>(
                    value: 1440,
                    child: Text('1 día antes'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _reminderMinutesBefore = value),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveEvent,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Guardar evento'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.calendar,
                  foregroundColor: AppColors.background,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateTimeTile({
    required String label,
    required DateTime value,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: const Icon(Icons.schedule, color: AppColors.calendar),
      title: Text(label, style: const TextStyle(fontSize: 12)),
      subtitle: Text(_formatDateTime(value)),
      trailing: const Icon(Icons.edit_calendar_outlined, size: 20),
      onTap: onTap,
    );
  }

  Future<void> _selectDateTime({required bool isStart}) async {
    final current = isStart ? _startAt : _endAt;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selectedDate == null || !mounted) {
      return;
    }
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (selectedTime == null || !mounted) {
      return;
    }

    final selectedDateTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
    setState(() {
      if (isStart) {
        _startAt = selectedDateTime;
      } else {
        _endAt = selectedDateTime;
      }
    });
  }

  Future<void> _saveEvent() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (!_startAt.isBefore(_endAt)) {
      setState(() {});
      return;
    }
    if (_recurrenceUntil != null &&
        DateTime(
          _recurrenceUntil!.year,
          _recurrenceUntil!.month,
          _recurrenceUntil!.day,
        ).isBefore(DateTime(_startAt.year, _startAt.month, _startAt.day))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La fecha final debe ser igual o posterior al inicio.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final existing = widget.existingEvent;
      final now = DateTime.now().toUtc();
      final event = CalendarEvent()
        ..id = existing?.id ?? CalendarEvent().id
        ..uuid = existing?.uuid ?? now.microsecondsSinceEpoch.toString()
        ..title = _titleController.text.trim()
        ..description = _optionalText(_descriptionController.text)
        ..location = _optionalText(_locationController.text)
        ..guests = _guestsController.text
            .split(',')
            .map((guest) => guest.trim())
            .where((guest) => guest.isNotEmpty)
            .toSet()
            .toList()
        ..startAt = _startAt.toUtc()
        ..endAt = _endAt.toUtc()
        ..reminderMinutesBefore = _reminderMinutesBefore
        ..recurrenceFrequency = _recurrenceFrequency
        ..recurrenceInterval = _recurrenceFrequency == CalendarRecurrence.custom
            ? int.parse(_recurrenceIntervalController.text)
            : 1
        ..recurrenceUnit = _recurrenceUnit
        ..recurrenceUntil =
            _recurrenceFrequency == CalendarRecurrence.noRepeat ||
                _recurrenceUntil == null
            ? null
            : DateTime.utc(
                _recurrenceUntil!.year,
                _recurrenceUntil!.month,
                _recurrenceUntil!.day,
              )
        ..createdAt = existing?.createdAt ?? now
        ..updatedAt = now;

      final controller = ref.read(calendarControllerProvider.notifier);
      final events = await controller.getEvents();
      final conflicts = CalendarScheduling.findEventConflicts(events, event);
      if (conflicts.isNotEmpty) {
        final suggestion = CalendarScheduling.suggestNextAvailableSlot(
          events,
          desiredStart: _startAt,
          duration: _endAt.difference(_startAt),
          excludingUuid: event.uuid,
          recurrenceTemplate: event,
        );
        final choice = await _confirmConflicts(conflicts, suggestion);
        if (!mounted || choice == null || choice == _ConflictChoice.cancel) {
          return;
        }
        if (choice == _ConflictChoice.useSuggestion && suggestion != null) {
          event
            ..startAt = suggestion.toUtc()
            ..endAt = suggestion.add(_endAt.difference(_startAt)).toUtc();
        }
      }

      final reminderResult = await controller.saveEvent(event);
      if (mounted) {
        final reminderMessage = switch (reminderResult) {
          CalendarReminderResult.scheduled => 'Recordatorio programado.',
          CalendarReminderResult.permissionDenied =>
            'Evento guardado. Activa los permisos para recibir recordatorios.',
          CalendarReminderResult.unsupportedPlatform =>
            'Los recordatorios no están disponibles en esta plataforma.',
          CalendarReminderResult.none when _reminderMinutesBefore != null =>
            'El horario del recordatorio ya pasó.',
          CalendarReminderResult.none => null,
        };
        if (reminderMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(reminderMessage)));
        }
        context.pop();
      }
    } on CalendarReminderSchedulingException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'El evento se guardó, pero no se pudo programar el recordatorio: $error',
            ),
          ),
        );
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar el evento: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<_ConflictChoice?> _confirmConflicts(
    List<CalendarEvent> conflicts,
    DateTime? suggestion,
  ) {
    return showDialog<_ConflictChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Conflicto de horario'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Este evento se cruza con:'),
            const SizedBox(height: 8),
            for (final event in conflicts.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${event.title} · ${_formatTime(event.startAt.toLocal())}',
                ),
              ),
            if (conflicts.length > 3)
              Text('Y ${conflicts.length - 3} evento(s) más.'),
            if (suggestion != null) ...[
              const SizedBox(height: 12),
              Text(
                'Siguiente horario disponible: ${_formatDateTime(suggestion)}',
              ),
            ] else ...[
              const SizedBox(height: 12),
              const Text(
                'No encontré un horario libre en los próximos 14 días.',
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _ConflictChoice.cancel),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _ConflictChoice.saveAnyway),
            child: const Text('Guardar igual'),
          ),
          if (suggestion != null)
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _ConflictChoice.useSuggestion),
              child: const Text('Usar sugerencia'),
            ),
        ],
      ),
    );
  }

  Future<void> _selectRecurrenceEnd() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _recurrenceUntil ?? _startAt,
      firstDate: DateTime(_startAt.year, _startAt.month, _startAt.day),
      lastDate: DateTime(2100),
    );
    if (selectedDate != null && mounted) {
      setState(() {
        _recurrenceUntil = DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day,
        );
      });
    }
  }

  String? _optionalText(String value) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    return '${_weekday(local.weekday)}, ${local.day} ${_month(local.month)}'
        ' · ${_formatTime(local)}';
  }

  String _formatDate(DateTime value) =>
      '${value.day} ${_month(value.month)} ${value.year}';

  String _formatTime(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  String _weekday(int weekday) => const [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ][weekday - 1];

  String _month(int month) => const [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ][month - 1];
}
