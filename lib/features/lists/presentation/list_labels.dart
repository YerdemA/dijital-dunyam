import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:material_ui/material_ui.dart';

/// Template-dependent wording ("Okuyorum" vs "İzliyorum") and icons.
extension CollectionTemplateLabels on CollectionTemplate {
  String label(AppLocalizations l10n) => switch (this) {
    CollectionTemplate.book => l10n.templateBook,
    CollectionTemplate.movie => l10n.templateMovie,
    CollectionTemplate.series => l10n.templateSeries,
    CollectionTemplate.game => l10n.templateGame,
    CollectionTemplate.custom => l10n.templateCustom,
  };

  IconData get icon => switch (this) {
    CollectionTemplate.book => Icons.menu_book_outlined,
    CollectionTemplate.movie => Icons.movie_outlined,
    CollectionTemplate.series => Icons.live_tv_outlined,
    CollectionTemplate.game => Icons.sports_esports_outlined,
    CollectionTemplate.custom => Icons.collections_bookmark_outlined,
  };

  String subtitleLabel(AppLocalizations l10n) => switch (this) {
    CollectionTemplate.book => l10n.subtitleBook,
    CollectionTemplate.movie => l10n.subtitleMovie,
    CollectionTemplate.series => l10n.subtitleSeries,
    CollectionTemplate.game => l10n.subtitleGame,
    CollectionTemplate.custom => l10n.subtitleCustom,
  };

  String statusLabel(AppLocalizations l10n, ItemStatus status) => switch ((
    this,
    status,
  )) {
    (CollectionTemplate.book, ItemStatus.planned) => l10n.statusBookPlanned,
    (CollectionTemplate.book, ItemStatus.inProgress) =>
      l10n.statusBookInProgress,
    (CollectionTemplate.book, ItemStatus.done) => l10n.statusBookDone,
    (CollectionTemplate.book, ItemStatus.dropped) => l10n.statusBookDropped,
    (CollectionTemplate.movie, ItemStatus.planned) => l10n.statusMoviePlanned,
    (CollectionTemplate.movie, ItemStatus.inProgress) =>
      l10n.statusMovieInProgress,
    (CollectionTemplate.movie, ItemStatus.done) => l10n.statusMovieDone,
    (CollectionTemplate.movie, ItemStatus.dropped) => l10n.statusMovieDropped,
    (CollectionTemplate.series, ItemStatus.planned) => l10n.statusSeriesPlanned,
    (CollectionTemplate.series, ItemStatus.inProgress) =>
      l10n.statusSeriesInProgress,
    (CollectionTemplate.series, ItemStatus.done) => l10n.statusSeriesDone,
    (CollectionTemplate.series, ItemStatus.dropped) => l10n.statusSeriesDropped,
    (CollectionTemplate.game, ItemStatus.planned) => l10n.statusGamePlanned,
    (CollectionTemplate.game, ItemStatus.inProgress) =>
      l10n.statusGameInProgress,
    (CollectionTemplate.game, ItemStatus.done) => l10n.statusGameDone,
    (CollectionTemplate.game, ItemStatus.dropped) => l10n.statusGameDropped,
    (CollectionTemplate.custom, ItemStatus.planned) => l10n.statusCustomPlanned,
    (CollectionTemplate.custom, ItemStatus.inProgress) =>
      l10n.statusCustomInProgress,
    (CollectionTemplate.custom, ItemStatus.done) => l10n.statusCustomDone,
    (CollectionTemplate.custom, ItemStatus.dropped) => l10n.statusCustomDropped,
  };
}

extension ItemStatusIcon on ItemStatus {
  IconData get icon => switch (this) {
    ItemStatus.planned => Icons.bookmark_border,
    ItemStatus.inProgress => Icons.play_circle_outline,
    ItemStatus.done => Icons.check_circle_outline,
    ItemStatus.dropped => Icons.pause_circle_outline,
  };
}
