/// Central configuration for FocusPath's existing Vercel backend and Supabase project.
///
/// NOTE: Mentor Mode endpoints are intentionally excluded per product scope.
/// Co-Op Accountability (Study Partner / Friend Invites) endpoints are retained.
class AppConfig {
  const AppConfig._();

  /// Existing production Vercel Express backend base URL.
  static const String apiBaseUrl = String.fromEnvironment(
    'FOCUSPATH_API_URL',
    defaultValue: 'https://focuspath-black.vercel.app/api',
  );

  /// Optional direct Supabase credentials for future realtime/SDK hooks.
  /// Authentication and state persistence run through the Vercel API by default
  /// so server-side secrets (such as GEMINI_API_KEY) remain protected.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static bool get hasDirectSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  // Auth endpoints (Vercel -> Supabase Auth)
  static const String authSignup = '/auth/signup';
  static const String authLogin = '/auth/login';
  static const String authRefresh = '/auth/refresh';
  static const String authLogout = '/auth/logout';

  // Unified app state sync endpoints (Vercel -> save_app_state RPC)
  static const String appState = '/state';

  // AI endpoints (kept server-side on Vercel to protect GEMINI_API_KEY)
  static const String aiRoadmap = '/ai/roadmap';
  static const String aiMilestoneActions = '/ai/milestone-actions';

  // Co-Op Study Partner endpoints (RETAINED — Mentor Mode strictly excluded)
  static const String usersSearch = '/users/search';
  static const String partnersInvite = '/partners/invite';
  static const String partnersOverview = '/partners/overview';
  static const String partnersRespond = '/partners/respond';
  static const String partnersInteract = '/partners/interact';

  // Dedicated Todo CRUD endpoints
  static const String todos = '/todos';
}
