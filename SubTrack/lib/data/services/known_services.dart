import '../../models/category.dart';

/// A service SubTrack recognises by its sender address.
class KnownService {
  final String name;
  final List<String> domains;
  final List<String> keywords;
  final String categoryId;
  final String? accountUrl;

  /// TMDB "watch provider" id, used for the content-overlap screen.
  final int? tmdbProviderId;

  /// For senders that also send non-subscription email (e.g. Amazon orders):
  /// the email must match this pattern to count as this service.
  final String? mustMention;

  /// Extra Gmail search words for senders that mostly send orders.
  final String? gmailHint;

  const KnownService(
    this.name, {
    required this.domains,
    this.keywords = const [],
    required this.categoryId,
    this.accountUrl,
    this.tmdbProviderId,
    this.mustMention,
    this.gmailHint,
  });

  /// Gmail search that finds this service's emails (approach A).
  String get gmailQuery {
    final base = domains.isNotEmpty ? 'from:(${domains.join(' OR ')})' : '"${keywords.first}"';
    return gmailHint == null ? base : '$base $gmailHint';
  }

  bool matches(String domain, String fromName, String subject, [String body = '']) {
    if (mustMention != null && !RegExp(mustMention!, caseSensitive: false).hasMatch('$subject\n$body')) return false;
    for (final d in domains) {
      if (domain == d || domain.endsWith('.$d')) return true;
    }
    final text = '${fromName.toLowerCase()} ${subject.toLowerCase()}';
    for (final k in keywords) {
      if (RegExp('\\b${RegExp.escape(k)}\\b').hasMatch(text)) return true;
    }
    return false;
  }
}

/// Services checked first, most specific first (e.g. YouTube before Google).
const List<KnownService> knownServices = [
  // ---------- films & series ----------
  KnownService(
    'Netflix',
    domains: ['netflix.com'],
    keywords: ['netflix'],
    categoryId: Category.films,
    accountUrl: 'https://www.netflix.com/account',
    tmdbProviderId: 8,
  ),
  KnownService(
    'Disney+',
    domains: ['disneyplus.com'],
    keywords: ['disney+', 'disney plus'],
    categoryId: Category.films,
    accountUrl: 'https://www.disneyplus.com/account',
    tmdbProviderId: 337,
  ),
  KnownService(
    'Amazon Prime',
    domains: ['amazon.com', 'amazon.com.tr', 'amazon.de', 'amazon.co.uk', 'amazon.fr', 'amazon.it', 'amazon.es', 'amazon.nl', 'amazon.ca'],
    keywords: ['amazon prime'],
    gmailHint: '(prime OR üyelik OR üyeliğiniz OR membership)',
    mustMention: r'prime\s+(üyeliğ|üyelik|uyelik|membership|abonelik|aboneliğ)|(üyelik|membership)\s+(ücret|fee)|prime video',
    categoryId: Category.films,
    accountUrl: 'https://www.amazon.com.tr/prime',
    tmdbProviderId: 119,
  ),
  KnownService(
    'Trendyol Plus',
    domains: ['trendyol.com'],
    keywords: ['trendyol plus'],
    gmailHint: '(plus OR üyelik OR üyeliğiniz)',
    mustMention: r'(trendyol\s+)?plus\s+(üyeliğ|üyelik|uyelik|abonelik|aboneliğ)|trendyol plus',
    categoryId: Category.other,
    accountUrl: 'https://www.trendyol.com/plus',
  ),
  KnownService(
    'Hepsiburada Premium',
    domains: ['hepsiburada.com'],
    keywords: ['hepsiburada premium'],
    gmailHint: '(premium OR üyelik OR üyeliğiniz)',
    mustMention: r'premium\s+(üyeliğ|üyelik|uyelik|abonelik|aboneliğ)|hepsiburada premium',
    categoryId: Category.other,
    accountUrl: 'https://www.hepsiburada.com/premium',
  ),
  KnownService(
    'Uber One',
    domains: ['uber.com'],
    keywords: ['uber one'],
    gmailHint: '"uber one"',
    mustMention: r'uber one',
    categoryId: Category.other,
    accountUrl: 'https://account.uber.com',
  ),
  KnownService(
    // In Türkiye Prime Video comes with Amazon Prime: one subscription.
    'Amazon Prime',
    domains: ['primevideo.com'],
    keywords: ['prime video'],
    categoryId: Category.films,
    accountUrl: 'https://www.primevideo.com/settings',
    tmdbProviderId: 119,
  ),
  KnownService(
    'Apple TV+',
    domains: [],
    keywords: ['apple tv+', 'apple tv'],
    categoryId: Category.films,
    accountUrl: 'https://tv.apple.com/settings',
    tmdbProviderId: 350,
  ),
  KnownService(
    'MUBI',
    domains: ['mubi.com'],
    keywords: ['mubi'],
    categoryId: Category.films,
    accountUrl: 'https://mubi.com/account',
    tmdbProviderId: 11,
  ),
  KnownService(
    'HBO Max',
    domains: ['hbomax.com', 'max.com'],
    keywords: ['hbo max'],
    categoryId: Category.films,
    accountUrl: 'https://auth.max.com/subscription',
    tmdbProviderId: 1899,
  ),
  KnownService(
    'Paramount+',
    domains: ['paramountplus.com'],
    keywords: ['paramount+'],
    categoryId: Category.films,
    accountUrl: 'https://www.paramountplus.com/account/',
    tmdbProviderId: 531,
  ),
  KnownService(
    'Crunchyroll',
    domains: ['crunchyroll.com'],
    keywords: ['crunchyroll'],
    categoryId: Category.films,
    accountUrl: 'https://www.crunchyroll.com/account',
    tmdbProviderId: 283,
  ),
  KnownService(
    'Hulu',
    domains: ['hulu.com'],
    keywords: ['hulu'],
    categoryId: Category.films,
    accountUrl: 'https://secure.hulu.com/account',
    tmdbProviderId: 15,
  ),
  KnownService(
    'Exxen',
    domains: ['exxen.com'],
    keywords: ['exxen'],
    categoryId: Category.films,
    accountUrl: 'https://www.exxen.com/tr/profile',
  ),
  KnownService('Gain', domains: ['gain.tv'], categoryId: Category.films, accountUrl: 'https://www.gain.tv'),
  KnownService('TOD', domains: ['tod.tv'], keywords: ['tod tv'], categoryId: Category.sports, accountUrl: 'https://www.tod.tv'),
  KnownService('Tabii', domains: ['tabii.com'], keywords: ['tabii'], categoryId: Category.films, accountUrl: 'https://www.tabii.com'),
  KnownService(
    'YouTube Premium',
    domains: ['youtube.com'],
    keywords: ['youtube premium', 'youtube music'],
    categoryId: Category.films,
    accountUrl: 'https://www.youtube.com/paid_memberships',
  ),
  // ---------- music & audio ----------
  KnownService(
    'Spotify Premium',
    domains: ['spotify.com'],
    keywords: ['spotify'],
    categoryId: Category.music,
    accountUrl: 'https://www.spotify.com/account/subscription/',
  ),
  KnownService(
    'Apple Music',
    domains: [],
    keywords: ['apple music'],
    categoryId: Category.music,
    accountUrl: 'https://music.apple.com/account',
  ),
  KnownService(
    'Deezer',
    domains: ['deezer.com'],
    keywords: ['deezer'],
    categoryId: Category.music,
    accountUrl: 'https://www.deezer.com/account/subscription',
  ),
  KnownService('Tidal', domains: ['tidal.com'], keywords: ['tidal'], categoryId: Category.music, accountUrl: 'https://account.tidal.com'),
  KnownService(
    'Audible',
    domains: ['audible.com', 'audible.co.uk', 'audible.de'],
    keywords: ['audible'],
    categoryId: Category.music,
    accountUrl: 'https://www.audible.com/account',
  ),
  KnownService(
    'Storytel',
    domains: ['storytel.com'],
    keywords: ['storytel'],
    categoryId: Category.education,
    accountUrl: 'https://www.storytel.com/account',
  ),
  // ---------- education ----------
  KnownService(
    'Coursera Plus',
    domains: ['coursera.org'],
    keywords: ['coursera'],
    categoryId: Category.education,
    accountUrl: 'https://www.coursera.org/my-purchases',
  ),
  KnownService(
    'Udemy',
    domains: ['udemy.com'],
    keywords: ['udemy'],
    categoryId: Category.education,
    accountUrl: 'https://www.udemy.com/user/edit-account/',
  ),
  KnownService(
    'Duolingo',
    domains: ['duolingo.com'],
    keywords: ['duolingo'],
    categoryId: Category.education,
    accountUrl: 'https://www.duolingo.com/settings/subscription',
  ),
  KnownService(
    'Babbel',
    domains: ['babbel.com'],
    keywords: ['babbel'],
    categoryId: Category.education,
    accountUrl: 'https://my.babbel.com/subscription',
  ),
  KnownService(
    'LinkedIn Learning',
    domains: ['linkedin.com'],
    keywords: ['linkedin premium', 'linkedin learning'],
    categoryId: Category.education,
    accountUrl: 'https://www.linkedin.com/premium/manage/',
  ),
  KnownService(
    'Skillshare',
    domains: ['skillshare.com'],
    keywords: ['skillshare'],
    categoryId: Category.education,
    accountUrl: 'https://www.skillshare.com/settings/payments',
  ),
  KnownService('Brilliant', domains: ['brilliant.org'], categoryId: Category.education, accountUrl: 'https://brilliant.org/account/'),
  KnownService(
    'Medium',
    domains: ['medium.com'],
    keywords: ['medium membership'],
    categoryId: Category.education,
    accountUrl: 'https://medium.com/me/settings/membership',
  ),
  // ---------- gaming ----------
  KnownService(
    'Xbox Game Pass',
    domains: ['xbox.com'],
    keywords: ['game pass', 'xbox'],
    categoryId: Category.gaming,
    accountUrl: 'https://account.microsoft.com/services',
  ),
  KnownService(
    'PlayStation Plus',
    domains: ['playstation.com', 'sonyentertainmentnetwork.com'],
    keywords: ['playstation plus', 'ps plus'],
    categoryId: Category.gaming,
    accountUrl: 'https://www.playstation.com/acct/management',
  ),
  KnownService(
    'Nintendo Switch Online',
    domains: ['nintendo.com', 'nintendo.net'],
    keywords: ['nintendo switch online'],
    categoryId: Category.gaming,
    accountUrl: 'https://accounts.nintendo.com',
  ),
  KnownService('EA Play', domains: ['ea.com'], keywords: ['ea play'], categoryId: Category.gaming, accountUrl: 'https://myaccount.ea.com'),
  KnownService(
    'Ubisoft+',
    domains: ['ubisoft.com'],
    keywords: ['ubisoft+'],
    categoryId: Category.gaming,
    accountUrl: 'https://account.ubisoft.com',
  ),
  KnownService(
    'Discord Nitro',
    domains: ['discord.com', 'discordapp.com'],
    keywords: ['nitro'],
    categoryId: Category.gaming,
    accountUrl: 'https://discord.com/settings/subscriptions',
  ),
  // ---------- sports & fitness ----------
  KnownService(
    'Strava',
    domains: ['strava.com'],
    keywords: ['strava'],
    categoryId: Category.sports,
    accountUrl: 'https://www.strava.com/account',
  ),
  KnownService(
    'Nike Training',
    domains: ['nike.com'],
    keywords: ['nike'],
    categoryId: Category.sports,
    accountUrl: 'https://www.nike.com/member/settings',
  ),
  KnownService(
    'Peloton',
    domains: ['onepeloton.com'],
    keywords: ['peloton'],
    categoryId: Category.sports,
    accountUrl: 'https://members.onepeloton.com/preferences/subscriptions',
  ),
  KnownService(
    'Fitbit Premium',
    domains: ['fitbit.com'],
    keywords: ['fitbit'],
    categoryId: Category.sports,
    accountUrl: 'https://www.fitbit.com/settings/subscription',
  ),
  KnownService(
    'MyFitnessPal',
    domains: ['myfitnesspal.com'],
    keywords: ['myfitnesspal'],
    categoryId: Category.sports,
    accountUrl: 'https://www.myfitnesspal.com/account/settings',
  ),
  KnownService(
    'DAZN',
    domains: ['dazn.com'],
    keywords: ['dazn'],
    categoryId: Category.sports,
    accountUrl: 'https://www.dazn.com/myaccount',
  ),
  KnownService(
    'beIN CONNECT',
    domains: ['beinconnect.com.tr'],
    keywords: ['bein connect'],
    categoryId: Category.sports,
    accountUrl: 'https://www.beinconnect.com.tr',
  ),
  // ---------- productivity & cloud ----------
  KnownService(
    'Notion',
    domains: ['notion.so', 'makenotion.com'],
    keywords: ['notion'],
    categoryId: Category.productivity,
    accountUrl: 'https://www.notion.so/my-account',
  ),
  KnownService(
    'ChatGPT Plus',
    domains: ['openai.com'],
    keywords: ['chatgpt'],
    categoryId: Category.productivity,
    accountUrl: 'https://chatgpt.com/#settings/Subscription',
  ),
  KnownService(
    'Claude Pro',
    domains: ['anthropic.com'],
    keywords: ['claude pro'],
    categoryId: Category.productivity,
    accountUrl: 'https://claude.ai/settings/billing',
  ),
  KnownService(
    'GitHub',
    domains: ['github.com'],
    keywords: ['github'],
    categoryId: Category.productivity,
    accountUrl: 'https://github.com/settings/billing',
  ),
  KnownService(
    'Figma',
    domains: ['figma.com'],
    keywords: ['figma'],
    categoryId: Category.productivity,
    accountUrl: 'https://www.figma.com/settings',
  ),
  KnownService(
    'Canva Pro',
    domains: ['canva.com'],
    keywords: ['canva'],
    categoryId: Category.productivity,
    accountUrl: 'https://www.canva.com/settings/billing-and-teams',
  ),
  KnownService(
    'Adobe Creative Cloud',
    domains: ['adobe.com'],
    keywords: ['adobe'],
    categoryId: Category.productivity,
    accountUrl: 'https://account.adobe.com/plans',
  ),
  KnownService(
    'Dropbox',
    domains: ['dropbox.com'],
    keywords: ['dropbox'],
    categoryId: Category.productivity,
    accountUrl: 'https://www.dropbox.com/account/plan',
  ),
  KnownService(
    'Microsoft 365',
    domains: ['microsoft.com'],
    keywords: ['microsoft 365', 'office 365'],
    categoryId: Category.productivity,
    accountUrl: 'https://account.microsoft.com/services',
  ),
  KnownService(
    'Google One',
    domains: [],
    keywords: ['google one'],
    categoryId: Category.productivity,
    accountUrl: 'https://one.google.com/settings',
  ),
  KnownService(
    'iCloud+',
    domains: [],
    keywords: ['icloud'],
    categoryId: Category.productivity,
    accountUrl: 'https://www.icloud.com/settings/',
  ),
  KnownService(
    'Grammarly',
    domains: ['grammarly.com'],
    keywords: ['grammarly'],
    categoryId: Category.productivity,
    accountUrl: 'https://account.grammarly.com/subscription',
  ),
  KnownService(
    '1Password',
    domains: ['1password.com'],
    keywords: ['1password'],
    categoryId: Category.productivity,
    accountUrl: 'https://my.1password.com/billing',
  ),
  KnownService(
    'NordVPN',
    domains: ['nordvpn.com', 'nordaccount.com'],
    keywords: ['nordvpn'],
    categoryId: Category.productivity,
    accountUrl: 'https://my.nordaccount.com/dashboard/',
  ),
];

KnownService? findKnownService(String domain, String fromName, String subject, [String text = '']) {
  for (final s in knownServices) {
    if (s.matches(domain, fromName, subject, text)) return s;
  }
  return null;
}

KnownService? knownServiceByName(String name) {
  final n = name.toLowerCase();
  for (final s in knownServices) {
    if (s.name.toLowerCase() == n) return s;
  }
  for (final s in knownServices) {
    if (n.contains(s.name.toLowerCase()) || s.keywords.any((k) => n.contains(k))) return s;
  }
  return null;
}
