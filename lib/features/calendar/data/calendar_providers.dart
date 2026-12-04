import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/calendar/data/calendar_transfer.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'calendar_providers.g.dart';

@Riverpod(keepAlive: true)
EventRepository eventRepository(Ref ref) =>
    DriftEventRepository(ref.watch(appDatabaseProvider));

@riverpod
CalendarTransfer calendarTransfer(Ref ref) =>
    CalendarTransfer(ref.watch(eventRepositoryProvider));
