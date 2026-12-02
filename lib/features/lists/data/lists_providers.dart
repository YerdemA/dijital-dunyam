import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/lists/data/drift_collection_repository.dart';
import 'package:dijital_dunyam/features/lists/domain/collection_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'lists_providers.g.dart';

@Riverpod(keepAlive: true)
CollectionRepository collectionRepository(Ref ref) =>
    DriftCollectionRepository(ref.watch(appDatabaseProvider));
