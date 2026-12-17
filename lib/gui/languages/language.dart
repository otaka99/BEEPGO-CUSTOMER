class Language {
  final int id;
  final String flag;
  final String name;
  final String languageCode;

  Language(this.id, this.flag, this.name, this.languageCode);

  static List<Language> languageList() {
    // Arabic and English only
    return <Language>[
      Language(1, "🇪🇬", "العربية", "ar"),
      Language(2, "🇬🇧", "English", "en"),
    ];
  }
}
