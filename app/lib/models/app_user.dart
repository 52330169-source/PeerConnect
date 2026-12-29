/// The three role panels of the app.
enum Panel {
  student('Student'),
  tutor('Peer Tutor'),
  admin('Admin');

  const Panel(this.title);

  final String title;
}

/// The logged-in user as reported by the server. [panels] only decides what the
/// app shows; the server checks the role again on every protected request.
class AppUser {
  const AppUser({
    required this.fullName,
    required this.email,
    required this.panels,
  });

  final String fullName;
  final String email;

  /// Never empty. The first one opens after login.
  final List<Panel> panels;

  /// Returns null if the reply does not describe a valid user.
  static AppUser? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final name = json['full_name'];
    final email = json['email'];
    final names = json['panels'];
    if (name is! String || email is! String || names is! List) return null;

    final panels = [
      for (final panel in Panel.values)
        if (names.contains(panel.name)) panel,
    ];
    if (panels.isEmpty) return null;
    // A tutor's own panel comes first.
    if (panels.contains(Panel.tutor)) {
      panels
        ..remove(Panel.tutor)
        ..insert(0, Panel.tutor);
    }
    return AppUser(fullName: name, email: email, panels: panels);
  }
}
