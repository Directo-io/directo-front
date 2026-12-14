import 'package:flutter/material.dart';

/// All UI strings. French is the default language, English is secondary.
/// Uses a simple map-based approach (no codegen) so the app builds without
/// a build_runner step.
class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static AppStrings of(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return AppStrings(locale);
  }

  bool get isFr => locale.languageCode != 'en';

  String _t(String fr, String en) => isFr ? fr : en;

  // Brand / app
  String get appName => 'Directo';
  String get appTagline => _t('Gestion des commandes & menus', 'Order & menu manager');

  // Auth
  String get login => _t('Connexion', 'Sign in');
  String get email => _t('E-mail', 'Email');
  String get password => _t('Mot de passe', 'Password');
  String get signInButton => _t('Se connecter', 'Sign in');
  String get loggingIn => _t('Connexion…', 'Signing in…');
  String get authError => _t('Identifiant ou mot de passe incorrect.', 'Incorrect email or password.');
  String get logout => _t('Déconnexion', 'Sign out');

  // Nav
  String get navOrders => _t('Commandes', 'Orders');
  String get navBrands => _t('Marques & dispo', 'Brands & availability');
  String get navAutoAccept => _t('Acceptation auto', 'Auto-accept');
  String get navPause => _t('Pause', 'Pause');
  String get navAddOrder => _t('Ajouter commande', 'Add order');
  String get navIntegration => _t('Intégration', 'Integration');
  String get navMenu => _t('Menus', 'Menus');
  String get navMenuUpload => _t('Import menu', 'Menu upload');
  String get navPrinters => _t('Imprimantes', 'Printers');
  String get navHistory => _t('Historique', 'History');
  String get navSettings => _t('Réglages', 'Settings');

  // Order status
  String get statusNew => _t('Nouvelle', 'New');
  String get statusActive => _t('En cours', 'Active');
  String get comingSoon => _t('Bientôt disponible', 'Coming soon');
  String get orderAccepted => _t('Commande acceptée', 'Order accepted');
  String get orderRejected => _t('Commande refusée', 'Order rejected');
  String get orderReady => _t('Commande prête', 'Order ready');
  String get ticketPrinted => _t('Ticket envoyé à l\'imprimante', 'Ticket sent to printer');
  String get noPrinter => _t('Aucune imprimante configurée', 'No printer configured');
  String get actionFailed => _t('Action impossible, réessayez.', 'Action failed, try again.');
  String get allBrandsPaused => _t('Toutes les marques sont en pause', 'All brands paused');
  String get autoAcceptOn => _t('Acceptation auto activée', 'Auto-accept on');
  String get autoAcceptOff => _t('Acceptation auto désactivée', 'Auto-accept off');
  String get statusPreparing => _t('En préparation', 'Preparing');
  String get statusReady => _t('Prête', 'Ready');
  String get statusDone => _t('Terminée', 'Completed');
  String get statusRejected => _t('Rejetée', 'Rejected');

  // Orders
  String get allBrands => _t('Tous', 'All');
  String get allChannels => _t('Tous les canaux', 'All channels');
  String get orderReceived => _t('Reçue', 'Received');
  String get prepTimer => _t('Prépa', 'Prep');
  String get accept => _t('Accepter', 'Accept');
  String get reject => _t('Refuser', 'Reject');
  String get markReady => _t('Marquer prête', 'Mark ready');
  String get reprint => _t('Réimprimer', 'Reprint');
  String get printTicket => _t('Imprimer ticket', 'Print ticket');
  String get customerNote => _t('Note client', 'Customer note');
  String get delivery => _t('Livraison', 'Delivery');
  String get pickup => _t('À emporter', 'Pickup');
  String get courier => _t('Coursier', 'Courier');
  String get courierEta => _t('arrive dans', 'arrives in');
  String get late => _t('EN RETARD', 'LATE');
  String get min => _t('min', 'min');
  String get rejectReason => _t('Motif du refus', 'Rejection reason');
  String get reasonOutOfStock => _t('Rupture de stock', 'Out of stock');
  String get reasonTooBusy => _t('Trop de commandes', 'Too busy');
  String get reasonClosing => _t('Fermeture', 'Closing');
  String get reasonOther => _t('Autre', 'Other');
  String get autoAccepted => _t('Acceptée automatiquement', 'Auto-accepted');
  String get cancel => _t('Annuler', 'Cancel');
  String get confirm => _t('Confirmer', 'Confirm');
  String get selectOrder => _t('Sélectionnez une commande', 'Select an order');
  String get selectOrderHint => _t('Choisissez une commande pour voir le détail', 'Choose an order to view details');
  String get noOrders => _t('Aucune commande', 'No orders');
  String get noOrdersHint => _t('Les nouvelles commandes apparaîtront ici.', 'New orders will appear here.');
  String get newOrderAlert => _t('Nouvelle commande !', 'New order!');
  String get newOrderDetail => _t('Une nouvelle commande vient d’arriver.', 'A new order just came in.');
  String get items => _t('articles', 'items');
  String get total => _t('Total', 'Total');
  String get paid => _t('Payée', 'Paid');
  String get unpaid => _t('Non payée', 'Unpaid');
  String get loading => _t('Chargement…', 'Loading…');
  String get error => _t('Une erreur est survenue', 'Something went wrong');
  String get retry => _t('Réessayer', 'Retry');
  String get offline => _t('Hors ligne', 'Offline');
  String get offlineHint =>
      _t('Mode hors ligne — les dernières données connues sont affichées.', 'Offline mode — showing last known data.');
  String get online => _t('En ligne', 'Online');
  String get goOffline => _t('Passer hors ligne', 'Go offline');
  String get goOnline => _t('Repasser en ligne', 'Go online');

  // Brands
  String get restaurantWide => _t('Tout le restaurant', 'Whole restaurant');
  String get pause => _t('Mettre en pause', 'Pause');
  String get resume => _t('Reprendre', 'Resume');
  String get paused => _t('En pause', 'Paused');
  String get open => _t('Ouvert', 'Open');
  String get closed => _t('Fermé', 'Closed');
  String get pauseDuration => _t('Durée de la pause', 'Pause duration');
  String get pause15 => _t('15 min', '15 min');
  String get pause30 => _t('30 min', '30 min');
  String get pause60 => _t('60 min', '60 min');
  String get untilEndService => _t('Fin de service', 'End of service');
  String get untilResume => _t('Jusqu’à reprise', 'Until I resume');
  String get resumesIn => _t('Reprise dans', 'Resumes in');
  String get busyMode => _t('Mode affluence', 'Busy mode');
  String get busyModeSub => _t('Ajouter du temps de préparation', 'Add prep time');
  String get schedule => _t('Planning', 'Schedule');
  String get maxOrderValue => _t('Valeur max', 'Max value');
  String get neverWhenPaused => _t('Jamais si en pause', 'Never when paused');
  String get prepAdd10 => _t('+10 min', '+10 min');
  String get prepAdd20 => _t('+20 min', '+20 min');
  String get prepNormal => _t('Normal', 'Normal');
  String get prepTime => _t('Temps de préparation', 'Prep time');
  String get openingHours => _t('Horaires d’ouverture', 'Opening hours');
  String get channel => _t('Canal', 'Channel');
  String get location => _t('Établissement', 'Location');

  // Menu
  String get categories => _t('Catégories', 'Categories');
  String get ruptures => _t('Ruptures', 'Out of stock');
  String get rupturesHint => _t('Activez les ruptures : articles et options indisponibles', 'Toggle out-of-stock items and options');
  String get itemUnavailable => _t('En rupture', 'Out of stock');
  String get itemAvailable => _t('Disponible', 'Available');
  String get menuItems => _t('Articles', 'Items');
  String get allCategories => _t('Tout', 'All');
  String lastUpdated(String time) => _t('Mis à jour à $time', 'Updated at $time');
  String get todayOnly => _t("Aujourd'hui seulement", 'Today only');
  String get untilTurnedOn => _t('Jusqu’à réactivation', 'Until I turn it back on');
  String get price => _t('Prix', 'Price');
  String get channelPrice => _t('Prix par canal', 'Channel price');
  String get visible => _t('Visible', 'Visible');
  String get hidden => _t('Masquée', 'Hidden');
  String get allergens => _t('Allergènes', 'Allergens');
  String get tags => _t('Étiquettes', 'Tags');
  String get options => _t('Options', 'Options');
  String get synced => _t('Synchronisé', 'Synced');
  String get pending => _t('En attente', 'Pending');
  String get syncError => _t('Erreur de sync', 'Sync error');
  String get addItem => _t('Ajouter un article', 'Add item');
  String get reorder => _t('Réorganiser', 'Reorder');
  String get save => _t('Enregistrer', 'Save');
  String get edit => _t('Modifier', 'Edit');
  String get manage => _t('Gérer', 'Manage');
  String get description => _t('Description', 'Description');

  // Menu upload
  String get pickFile => _t('Choisir une photo ou un PDF', 'Pick a photo or PDF');
  String get processing => _t('Extraction du menu…', 'Extracting menu…');
  String get reviewExtraction => _t('Vérifier le menu extrait', 'Review extracted menu');
  String get lowConfidence => _t('À vérifier', 'Check this');
  String get publishTo => _t('Publier vers', 'Publish to');
  String get publish => _t('Publier', 'Publish');
  String get published => _t('Menu publié !', 'Menu published!');
  String get extractionFailed => _t('Extraction impossible', 'Extraction failed');

  // Printers
  String get printers => _t('Imprimantes', 'Printers');
  String get online2 => _t('En ligne', 'Online');
  String get paperOut => _t('Papier manquant', 'Paper out');
  String get printerOffline => _t('Hors ligne', 'Offline');
  String get assignPrinter => _t('Assigner une imprimante', 'Assign printer');
  String get station => _t('Poste', 'Station');
  String get kitchen => _t('Cuisine', 'Kitchen');
  String get receipt => _t('Reçu', 'Receipt');
  String get ticketPreview => _t('Aperçu du ticket', 'Ticket preview');
  String get testPrint => _t('Test d’impression', 'Test print');
  String get copies => _t('Copies', 'Copies');
  String get autoPrintOnAccept => _t('Imprimer à l’acceptation', 'Auto-print on accept');
  String get printerName => _t('Nom', 'Name');
  String get paper => _t('Papier', 'Paper');
  String get status => _t('Statut', 'Status');

  // History
  String get search => _t('Rechercher n° / client', 'Search # / customer');
  String get filters => _t('Filtres', 'Filters');
  String get date => _t('Date', 'Date');
  String get daySummary => _t('Récapitulatif du jour', 'Day summary');
  String get revenue => _t('Chiffre d’affaires', 'Revenue');
  String get ordersCount => _t('commandes', 'orders');
  String get brand => _t('Marque', 'Brand');
  String get noResults => _t('Aucun résultat', 'No results');
  String get noResultsHint => _t('Essayez d’autres filtres ou une autre recherche.', 'Try other filters or another search.');

  // Settings
  String get language => _t('Langue', 'Language');
  String get french => 'Français';
  String get english => 'English';
  String get sound => _t('Son & volume', 'Sound & volume');
  String get volume => _t('Volume', 'Volume');
  String get playSound => _t('Tester le son', 'Test sound');
  String get pinLock => _t('Verrouillage PIN', 'PIN lock');
  String get pinLockOwner => _t('Verrouiller pour l’équipe', 'Lock for staff');
  String get pinLockOwnerDesc => _t('Protéger les réglages par un code PIN', 'Protect settings with a PIN');
  String get account => _t('Compte', 'Account');
  String get role => _t('Rôle', 'Role');
  String get roleOwner => _t('Propriétaire', 'Owner');
  String get roleStaff => _t('Équipe', 'Staff');

  // Dev panel
  String get devPanel => _t('Panneau de démo', 'Dev panel');
  String get simNewOrder => _t('Simuler une commande', 'Simulate new order');
  String get simLateOrder => _t('Simuler une commande en retard', 'Simulate late order');
  String get simPaperOut => _t('Papier manquant', 'Printer paper out');
  String get simOffline => _t('Basculer hors ligne', 'Toggle offline');
  String get simMenuExtraction => _t('Résultat d’extraction de menu', 'New menu extraction result');
  String get pickBrand => _t('Marque', 'Brand');
  String get pickChannel => _t('Canal', 'Channel');
  String get close => _t('Fermer', 'Close');
}
