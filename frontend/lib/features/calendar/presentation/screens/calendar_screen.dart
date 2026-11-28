import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/calendar_event.dart';
import '../../domain/calendar_recurrence.dart';
import '../calendar_controller.dart';

enum _CalendarView { day, week, month, agenda }

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _selectedDate = DateTime.now();
  _CalendarView _view = _CalendarView.month;

  @override
  Widget build(BuildContext context) {
    final eventsState = ref.watch(calendarControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Calendario'),
        actions: [
          IconButton(
            tooltip: 'Ir a hoy',
            onPressed: () => setState(() => _selectedDate = DateTime.now()),
            icon: const Icon(Icons.today_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: eventsState.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _buildError(error),
          data: (events) => Column(
            children: [
              _buildPeriodNavigation(),
              _buildViewSelector(),
              if (_view == _CalendarView.week) _buildWeekSelector(events),
              if (_view == _CalendarView.month) _buildMonthGrid(events),
              Expanded(
                child: _view == _CalendarView.month
                    ? _buildSelectedDayEvents(events)
                    : _view == _CalendarView.agenda
                    ? _buildAgendaEvents(events)
                    : _buildDaySchedule(events),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'calendar-add-event',
        backgroundColor: AppColors.calendar,
        foregroundColor: AppColors.background,
        onPressed: () => context.push('/agenda/evento', extra: _selectedDate),
        icon: const Icon(Icons.add),
        label: const Text('Evento'),
      ),
    );
  }

  Widget _buildError(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 36),
            const SizedBox(height: 12),
            const Text('No se pudo cargar el calendario.'),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(calendarControllerProvider),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodNavigation() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Periodo anterior',
            onPressed: () => _movePeriod(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              _periodLabel,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Periodo siguiente',
            onPressed: () => _movePeriod(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _buildViewSelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<_CalendarView>(
          segments: const [
            ButtonSegment(
              value: _CalendarView.day,
              icon: Icon(Icons.view_day_outlined),
              label: Text('Día'),
            ),
            ButtonSegment(
              value: _CalendarView.week,
              icon: Icon(Icons.view_week_outlined),
              label: Text('Semana'),
            ),
            ButtonSegment(
              value: _CalendarView.month,
              icon: Icon(Icons.calendar_month_outlined),
              label: Text('Mes'),
            ),
            ButtonSegment(
              value: _CalendarView.agenda,
              icon: Icon(Icons.view_agenda_outlined),
              label: Text('Agenda'),
            ),
          ],
          selected: {_view},
          showSelectedIcon: false,
          onSelectionChanged: (selection) =>
              setState(() => _view = selection.first),
        ),
      ),
    );
  }

  Widget _buildWeekSelector(List<CalendarEvent> events) {
    final firstDay = _startOfWeek(_selectedDate);
    final occurrences = CalendarRecurrence.expand(
      events,
      rangeStart: firstDay,
      rangeEnd: firstDay.add(const Duration(days: 7)),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          for (var index = 0; index < 7; index++)
            Expanded(
              child: _buildWeekDay(
                firstDay.add(Duration(days: index)),
                occurrences,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWeekDay(
    DateTime date,
    List<CalendarEventOccurrence> occurrences,
  ) {
    final selected = _isSameDay(date, _selectedDate);
    final hasEvents = occurrences.any(
      (occurrence) => _isSameDay(occurrence.startAt, date),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _selectedDate = date),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Text(
              _weekdayShort(date.weekday),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.calendar : Colors.transparent,
                shape: BoxShape.circle,
                border: _isSameDay(date, DateTime.now()) && !selected
                    ? Border.all(color: AppColors.calendar)
                    : null,
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  color: selected
                      ? AppColors.background
                      : AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: hasEvents
                    ? selected
                          ? AppColors.background
                          : AppColors.calendar
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthGrid(List<CalendarEvent> events) {
    final firstDay = DateTime(_selectedDate.year, _selectedDate.month, 1);
    final daysInMonth = DateTime(
      _selectedDate.year,
      _selectedDate.month + 1,
      0,
    ).day;
    final offset = (firstDay.weekday + 6) % 7;
    final cellCount = ((offset + daysInMonth + 6) ~/ 7) * 7;
    final occurrences = CalendarRecurrence.expand(
      events,
      rangeStart: firstDay,
      rangeEnd: DateTime(_selectedDate.year, _selectedDate.month + 1, 1),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Row(
            children: [
              for (final day in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        day,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(
            height: (cellCount ~/ 7) * 42,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cellCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
              ),
              itemBuilder: (context, index) {
                final dayNumber = index - offset + 1;
                if (dayNumber < 1 || dayNumber > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final date = DateTime(
                  _selectedDate.year,
                  _selectedDate.month,
                  dayNumber,
                );
                final isSelected = _isSameDay(date, _selectedDate);
                final isToday = _isSameDay(date, DateTime.now());
                final hasEvents = occurrences.any(
                  (occurrence) => _isSameDay(occurrence.startAt, date),
                );
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _selectedDate = date),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.calendar
                              : Colors.transparent,
                          shape: BoxShape.circle,
                          border: isToday && !isSelected
                              ? Border.all(color: AppColors.calendar)
                              : null,
                        ),
                        child: Text(
                          '$dayNumber',
                          style: TextStyle(
                            color: isSelected
                                ? AppColors.background
                                : AppColors.textPrimary,
                            fontWeight: isSelected || isToday
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: hasEvents
                              ? isSelected
                                    ? AppColors.background
                                    : AppColors.calendar
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDayEvents(List<CalendarEvent> allEvents) {
    final dayStart = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    final events = CalendarRecurrence.expand(
      allEvents,
      rangeStart: dayStart,
      rangeEnd: dayStart.add(const Duration(days: 1)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _formatLongDate(_selectedDate),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${events.length} ${events.length == 1 ? 'evento' : 'eventos'}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: events.isEmpty
              ? _buildEmptyDay()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _buildEventCard(events[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildAgendaEvents(List<CalendarEvent> allEvents) {
    final selectedDay = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    final events = CalendarRecurrence.expand(
      allEvents,
      rangeStart: selectedDay,
      rangeEnd: selectedDay.add(const Duration(days: 366)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
          child: Text(
            'Próximos eventos · ${_formatLongDate(_selectedDate)}',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: events.isEmpty
              ? _buildEmptyDay(message: 'No hay eventos próximos')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _buildEventCard(events[index], showDate: true),
                ),
        ),
      ],
    );
  }

  Widget _buildDaySchedule(List<CalendarEvent> allEvents) {
    final dayStart = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    final events = CalendarRecurrence.expand(
      allEvents,
      rangeStart: dayStart,
      rangeEnd: dayStart.add(const Duration(days: 1)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _formatLongDate(_selectedDate),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${events.length} ${events.length == 1 ? 'evento' : 'eventos'}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: events.isEmpty
              ? _buildEmptyDay()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final event = events[index];
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 48,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Text(
                              event.event.isAllDay
                                  ? 'Todo el día'
                                  : _formatTime(event.startAt),
                              style: const TextStyle(
                                color: AppColors.calendar,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: _buildEventCard(event, showTime: false),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyDay({String message = 'No hay eventos para este día'}) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.event_available_outlined,
              color: AppColors.calendar,
              size: 30,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            TextButton(
              onPressed: () =>
                  context.push('/agenda/evento', extra: _selectedDate),
              child: const Text('Crear evento'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventCard(
    CalendarEventOccurrence occurrence, {
    bool showDate = false,
    bool showTime = true,
  }) {
    final event = occurrence.event;
    final start = occurrence.startAt;
    final end = occurrence.endAt;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (event.linkedTaskUuid != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Este evento está vinculado a una tarea. Edítala desde Proyectos.',
                ),
              ),
            );
            return;
          }
          context.push('/agenda/evento', extra: event);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.calendar,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (showDate) ...[
                      const SizedBox(height: 4),
                      Text(
                        _formatLongDate(start),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (showTime) ...[
                      const SizedBox(height: 4),
                      Text(
                        event.isAllDay
                            ? 'Todo el día'
                            : '${_formatTime(start)} – ${_formatTime(end)}',
                        style: const TextStyle(
                          color: AppColors.calendar,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (event.location != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        event.location!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (event.recurrenceFrequency !=
                        CalendarRecurrence.noRepeat) ...[
                      const SizedBox(height: 4),
                      Text(
                        _recurrenceLabel(event),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    if (event.reminderMinutesBefore != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Recordatorio: ${_reminderLabel(event.reminderMinutesBefore!)}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (event.linkedTaskUuid == null)
                PopupMenuButton<String>(
                  tooltip: 'Opciones del evento',
                  onSelected: (action) {
                    if (action == 'delete') {
                      _deleteEvent(event);
                    } else {
                      context.push('/agenda/evento', extra: event);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                  ],
                )
              else
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Icon(Icons.link, color: AppColors.calendar),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteEvent(CalendarEvent event) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar evento'),
        content: Text('¿Quieres eliminar "${event.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (shouldDelete == true) {
      await ref
          .read(calendarControllerProvider.notifier)
          .deleteEvent(event.uuid);
    }
  }

  void _movePeriod(int offset) {
    setState(() {
      switch (_view) {
        case _CalendarView.day:
          _selectedDate = _selectedDate.add(Duration(days: offset));
        case _CalendarView.week:
        case _CalendarView.agenda:
          _selectedDate = _selectedDate.add(Duration(days: 7 * offset));
        case _CalendarView.month:
          final targetMonth = DateTime(
            _selectedDate.year,
            _selectedDate.month + offset,
          );
          final lastDay = DateTime(
            targetMonth.year,
            targetMonth.month + 1,
            0,
          ).day;
          _selectedDate = DateTime(
            targetMonth.year,
            targetMonth.month,
            _selectedDate.day.clamp(1, lastDay),
          );
      }
    });
  }

  DateTime get _periodStart =>
      _view == _CalendarView.week ? _startOfWeek(_selectedDate) : _selectedDate;

  String get _periodLabel {
    switch (_view) {
      case _CalendarView.day:
        return _formatLongDate(_selectedDate);
      case _CalendarView.week:
        final start = _periodStart;
        final end = start.add(const Duration(days: 6));
        return '${start.day} ${_month(start.month)} – '
            '${end.day} ${_month(end.month)} ${end.year}';
      case _CalendarView.month:
        return '${_month(_selectedDate.month)} ${_selectedDate.year}';
      case _CalendarView.agenda:
        return 'Agenda · ${_formatShortDate(_selectedDate)}';
    }
  }

  DateTime _startOfWeek(DateTime date) =>
      DateTime(date.year, date.month, date.day - date.weekday + 1);

  bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  String _formatLongDate(DateTime date) =>
      '${_weekday(date.weekday)}, ${date.day} de ${_month(date.month)}';

  String _formatTime(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';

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

  String _weekday(int weekday) => const [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ][weekday - 1];

  String _weekdayShort(int weekday) =>
      const ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'][weekday - 1];

  String _formatShortDate(DateTime date) =>
      '${date.day} ${_month(date.month)} ${date.year}';

  String _reminderLabel(int minutes) {
    if (minutes == 1440) return '1 día antes';
    if (minutes == 60) return '1 hora antes';
    return '$minutes min antes';
  }

  String _recurrenceLabel(CalendarEvent event) {
    final unit = switch (event.recurrenceFrequency) {
      CalendarRecurrence.daily => CalendarRecurrence.days,
      CalendarRecurrence.weekly => CalendarRecurrence.weeks,
      CalendarRecurrence.monthly => CalendarRecurrence.months,
      _ => event.recurrenceUnit,
    };
    final unitLabel = switch (unit) {
      CalendarRecurrence.days => 'día(s)',
      CalendarRecurrence.weeks => 'semana(s)',
      CalendarRecurrence.months => 'mes(es)',
      _ => 'intervalo(s)',
    };
    return 'Cada ${event.recurrenceInterval} $unitLabel';
  }
}
