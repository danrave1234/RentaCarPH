class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://pigfgxrnmgaxmdbjiazh.supabase.co',
  );

  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBpZ2ZneHJubWdheG1kYmppYXpoIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzOTUwMTAsImV4cCI6MjExMTk3MTAxMH0.mPNGJaC4aVC9Kgj0LTwiLA8zf3ceX8Or7grqWN4Rhxg',
  );
}
