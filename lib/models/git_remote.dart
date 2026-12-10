/// A repository's remote as a web site shows it: its home page and the
/// page of each commit, read from the URL Git fetches from.
class GitRemote {
  /// Creates the remote whose home page is [webUrl], on [host].
  const GitRemote({required this.host, required this.webUrl});

  /// Host names of the sites the app names, keyed by host.
  static const Map<String, String> _siteNames = {
    'github.com': 'GitHub',
    'gitlab.com': 'GitLab',
    'bitbucket.org': 'Bitbucket',
  };

  /// What a self-hosted GitLab's host names, such as `gitlab.example.com`.
  static const String _gitLabMark = 'gitlab';

  /// Suffix of a repository's clone URL, not part of its web page.
  static const String _gitSuffix = '.git';

  /// A scp-like SSH address: a user, its host after an at sign, then a
  /// colon and the repository's path.
  static final RegExp _scpLike = RegExp(r'^[^@/\s]+@([^:/\s]+):(.+)$');

  /// Group of [_scpLike] matching the host.
  static const int _scpHostGroup = 1;

  /// Group of [_scpLike] matching the repository's path.
  static const int _scpPathGroup = 2;

  /// URL schemes of a remote reached over the network.
  static const Set<String> _networkSchemes = {'https', 'http', 'ssh', 'git'};

  /// The remote's host, such as `github.com`.
  final String host;

  /// The repository's home page, such as `https://github.com/owner/repo`.
  final String webUrl;

  /// The remote at clone [url] (`https://…`, `ssh://…` or scp-like
  /// SSH); null when it is no network address, such
  /// as a local folder.
  static GitRemote? parse(String url) {
    final trimmed = url.trim();
    String host;
    String path;
    if (_scpLike.firstMatch(trimmed) case final match?) {
      host = match.group(_scpHostGroup)!;
      path = match.group(_scpPathGroup)!;
    } else {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || !_networkSchemes.contains(uri.scheme)) return null;
      host = uri.host;
      path = uri.path;
    }
    path = _trimSlashes(path);
    if (path.endsWith(_gitSuffix)) {
      path = path.substring(0, path.length - _gitSuffix.length);
    }
    if (host.isEmpty || path.isEmpty) return null;
    return GitRemote(host: host, webUrl: 'https://$host/$path');
  }

  /// The site's name, such as `GitHub`; its host when the app doesn't
  /// know it.
  String get siteName =>
      _siteNames[host] ?? (_isGitLab ? _siteNames['gitlab.com']! : host);

  /// The page of the commit [hash].
  String commitUrl(String hash) => switch (host) {
    'bitbucket.org' => '$webUrl/commits/$hash',
    _ when _isGitLab => '$webUrl/-/commit/$hash',
    _ => '$webUrl/commit/$hash',
  };

  /// Whether the site is a GitLab, gitlab.com or self-hosted.
  bool get _isGitLab => host.contains(_gitLabMark);

  /// [path] without the slashes at its ends.
  static String _trimSlashes(String path) =>
      path.replaceAll(RegExp(r'^/+|/+$'), '');
}
