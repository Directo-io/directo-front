/// UI strings structure for FR (default) / AR.
///
/// Scope today: main navigation, order tabs, pause. The rest of
/// the UI remains French; adding a string here + using it in the
/// widget is the whole recipe for extending coverage. Arabic uses
/// RTL automatically via the app locale.
class AppStrings {
  const AppStrings(this.language);

  final String language;

  bool get isArabic => language == 'ar';

  String get commandes => isArabic ? 'الطلبات' : 'Commandes';
  String get produits => isArabic ? 'المنتجات' : 'Produits';
  String get historique => isArabic ? 'السجل' : 'Historique';
  String get enCours => isArabic ? 'قيد التحضير' : 'En cours';
  String get terminees => isArabic ? 'منتهية' : 'Terminées';
  String get annulees => isArabic ? 'ملغاة' : 'Annulées';
  String get pause => isArabic ? 'إيقاف' : 'PAUSE';
  String get enPause => isArabic ? 'متوقف' : 'EN PAUSE';
  String get searchOrder => isArabic ? 'ابحث عن طلب' : 'Trouver une commande';
}
