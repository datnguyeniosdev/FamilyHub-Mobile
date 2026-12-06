/// Hook so shared widgets can show the user's language without knowing the app's dictionary.
/// The app sets [translate]; the default keeps the text as written.
String Function(String) translate = (s) => s;
