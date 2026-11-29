// Gerado automaticamente a partir do projeto Supabase FitPlan (supabase gen types).
// Para regenerar: npx supabase gen types typescript --project-id <ref> > src/lib/supabase/database.types.ts
export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[];

type Ts = string;

export type Database = {
  __InternalSupabase: { PostgrestVersion: '17.1' };
  public: {
    Tables: {
      chat_conversations: {
        Row: { created_at: Ts; id: string; title: string; updated_at: Ts; user_id: string };
        Insert: { created_at?: Ts; id?: string; title?: string; updated_at?: Ts; user_id: string };
        Update: { created_at?: Ts; id?: string; title?: string; updated_at?: Ts; user_id?: string };
        Relationships: [];
      };
      chat_messages: {
        Row: { content: string; conversation_id: string; created_at: Ts; id: string; role: string };
        Insert: { content: string; conversation_id: string; created_at?: Ts; id?: string; role: string };
        Update: { content?: string; conversation_id?: string; created_at?: Ts; id?: string; role?: string };
        Relationships: [];
      };
      exercises: {
        Row: { category_id: number; created_at: Ts; id: number; name: string; protects_tendon: boolean };
        Insert: { category_id: number; created_at?: Ts; id?: never; name: string; protects_tendon?: boolean };
        Update: { category_id?: number; created_at?: Ts; id?: never; name?: string; protects_tendon?: boolean };
        Relationships: [
          { foreignKeyName: 'exercises_category_id_fkey'; columns: ['category_id']; isOneToOne: false; referencedRelation: 'training_categories'; referencedColumns: ['id'] },
        ];
      };
      profiles: {
        Row: {
          age: number | null; avatar_path: string | null; created_at: Ts; display_name: string; height_cm: number | null;
          id: string; onboarded: boolean; show_in_ranking: boolean; updated_at: Ts; weight_kg: number | null;
        };
        Insert: {
          age?: number | null; avatar_path?: string | null; created_at?: Ts; display_name?: string; height_cm?: number | null;
          id: string; onboarded?: boolean; show_in_ranking?: boolean; updated_at?: Ts; weight_kg?: number | null;
        };
        Update: {
          age?: number | null; avatar_path?: string | null; created_at?: Ts; display_name?: string; height_cm?: number | null;
          id?: string; onboarded?: boolean; show_in_ranking?: boolean; updated_at?: Ts; weight_kg?: number | null;
        };
        Relationships: [];
      };
      run_points: {
        Row: { accuracy_m: number | null; altitude_m: number | null; id: number; latitude: number; longitude: number; recorded_at: Ts; run_id: string; seq: number };
        Insert: { accuracy_m?: number | null; altitude_m?: number | null; id?: never; latitude: number; longitude: number; recorded_at: Ts; run_id: string; seq: number };
        Update: { accuracy_m?: number | null; altitude_m?: number | null; id?: never; latitude?: number; longitude?: number; recorded_at?: Ts; run_id?: string; seq?: number };
        Relationships: [
          { foreignKeyName: 'run_points_run_id_fkey'; columns: ['run_id']; isOneToOne: false; referencedRelation: 'runs'; referencedColumns: ['id'] },
        ];
      };
      run_splits: {
        Row: { duration_seconds: number; elevation_gain_m: number; km: number; run_id: string };
        Insert: { duration_seconds: number; elevation_gain_m?: number; km: number; run_id: string };
        Update: { duration_seconds?: number; elevation_gain_m?: number; km?: number; run_id?: string };
        Relationships: [
          { foreignKeyName: 'run_splits_run_id_fkey'; columns: ['run_id']; isOneToOne: false; referencedRelation: 'runs'; referencedColumns: ['id'] },
        ];
      };
      runs: {
        Row: {
          avg_pace_sec_per_km: number | null; created_at: Ts; distance_m: number; elevation_gain_m: number; ended_at: Ts | null;
          id: string; is_simulated: boolean; kcal_estimated: number; moving_seconds: number; started_at: Ts; title: string;
          updated_at: Ts; user_id: string;
        };
        Insert: {
          avg_pace_sec_per_km?: number | null; created_at?: Ts; distance_m?: number; elevation_gain_m?: number; ended_at?: Ts | null;
          id?: string; is_simulated?: boolean; kcal_estimated?: number; moving_seconds?: number; started_at: Ts; title?: string;
          updated_at?: Ts; user_id: string;
        };
        Update: {
          avg_pace_sec_per_km?: number | null; created_at?: Ts; distance_m?: number; elevation_gain_m?: number; ended_at?: Ts | null;
          id?: string; is_simulated?: boolean; kcal_estimated?: number; moving_seconds?: number; started_at?: Ts; title?: string;
          updated_at?: Ts; user_id?: string;
        };
        Relationships: [];
      };
      sports: {
        Row: { created_at: Ts; id: number; name: string; slug: string };
        Insert: { created_at?: Ts; id?: never; name: string; slug: string };
        Update: { created_at?: Ts; id?: never; name?: string; slug?: string };
        Relationships: [];
      };
      training_categories: {
        Row: { attribute: string; color_token: string; created_at: Ts; id: number; name: string };
        Insert: { attribute: string; color_token?: string; created_at?: Ts; id?: never; name: string };
        Update: { attribute?: string; color_token?: string; created_at?: Ts; id?: never; name?: string };
        Relationships: [];
      };
      training_completions: {
        Row: { completed_at: Ts; day_exercise_id: string; id: string; user_id: string; week_number: number };
        Insert: { completed_at?: Ts; day_exercise_id: string; id?: string; user_id: string; week_number: number };
        Update: { completed_at?: Ts; day_exercise_id?: string; id?: string; user_id?: string; week_number?: number };
        Relationships: [];
      };
      training_day_exercises: {
        Row: { attribute_tag: string | null; created_at: Ts; day_id: string; exercise_id: number; id: string; position: number; prescription: string };
        Insert: { attribute_tag?: string | null; created_at?: Ts; day_id: string; exercise_id: number; id?: string; position: number; prescription: string };
        Update: { attribute_tag?: string | null; created_at?: Ts; day_id?: string; exercise_id?: number; id?: string; position?: number; prescription?: string };
        Relationships: [
          { foreignKeyName: 'training_day_exercises_day_id_fkey'; columns: ['day_id']; isOneToOne: false; referencedRelation: 'training_days'; referencedColumns: ['id'] },
          { foreignKeyName: 'training_day_exercises_exercise_id_fkey'; columns: ['exercise_id']; isOneToOne: false; referencedRelation: 'exercises'; referencedColumns: ['id'] },
        ];
      };
      training_days: {
        Row: { created_at: Ts; day_label: string; day_name: string; id: string; is_rest: boolean; plan_id: string; planned_tasks: number | null; position: number; title: string };
        Insert: { created_at?: Ts; day_label: string; day_name: string; id?: string; is_rest?: boolean; plan_id: string; planned_tasks?: number | null; position: number; title: string };
        Update: { created_at?: Ts; day_label?: string; day_name?: string; id?: string; is_rest?: boolean; plan_id?: string; planned_tasks?: number | null; position?: number; title?: string };
        Relationships: [
          { foreignKeyName: 'training_days_plan_id_fkey'; columns: ['plan_id']; isOneToOne: false; referencedRelation: 'training_plans'; referencedColumns: ['id'] },
        ];
      };
      training_plans: {
        Row: {
          archived_at: Ts | null; created_at: Ts; id: string; is_template: boolean; sport_id: number; started_on: string; status: string;
          template_id: string | null; title: string; updated_at: Ts; user_id: string | null; weeks: number;
        };
        Insert: {
          archived_at?: Ts | null; created_at?: Ts; id?: string; is_template?: boolean; sport_id: number; started_on?: string; status?: string;
          template_id?: string | null; title: string; updated_at?: Ts; user_id?: string | null; weeks?: number;
        };
        Update: {
          archived_at?: Ts | null; created_at?: Ts; id?: string; is_template?: boolean; sport_id?: number; started_on?: string; status?: string;
          template_id?: string | null; title?: string; updated_at?: Ts; user_id?: string | null; weeks?: number;
        };
        Relationships: [];
      };
      training_preferences: {
        Row: { created_at: Ts; days_per_week: number; equipment: number; goal: string | null; level: number; limitations: string[]; session_minutes: number; updated_at: Ts; user_id: string };
        Insert: { created_at?: Ts; days_per_week?: number; equipment?: number; goal?: string | null; level?: number; limitations?: string[]; session_minutes?: number; updated_at?: Ts; user_id: string };
        Update: { created_at?: Ts; days_per_week?: number; equipment?: number; goal?: string | null; level?: number; limitations?: string[]; session_minutes?: number; updated_at?: Ts; user_id?: string };
        Relationships: [];
      };
      user_improvements: {
        Row: { area: string; created_at: Ts; id: number; sport_id: number; user_id: string };
        Insert: { area: string; created_at?: Ts; id?: never; sport_id: number; user_id: string };
        Update: { area?: string; created_at?: Ts; id?: never; sport_id?: number; user_id?: string };
        Relationships: [];
      };
      user_scores: {
        Row: { completed_exercises: number; current_streak_days: number; last_activity_on: string | null; real_distance_m: number; real_runs: number; total_points: number; updated_at: Ts; user_id: string };
        Insert: { completed_exercises?: number; current_streak_days?: number; last_activity_on?: string | null; real_distance_m?: number; real_runs?: number; total_points?: number; updated_at?: Ts; user_id: string };
        Update: { completed_exercises?: number; current_streak_days?: number; last_activity_on?: string | null; real_distance_m?: number; real_runs?: number; total_points?: number; updated_at?: Ts; user_id?: string };
        Relationships: [];
      };
      user_sports: {
        Row: { created_at: Ts; is_primary: boolean; sport_id: number; user_id: string };
        Insert: { created_at?: Ts; is_primary?: boolean; sport_id: number; user_id: string };
        Update: { created_at?: Ts; is_primary?: boolean; sport_id?: number; user_id?: string };
        Relationships: [];
      };
    };
    Views: { [_ in never]: never };
    Functions: {
      create_plan_from_template: { Args: { p_sport_id: number }; Returns: string };
      get_leaderboard: {
        Args: { p_limit?: number };
        Returns: { current_streak_days: number; display_name: string; is_me: boolean; rank: number; total_points: number }[];
      };
    };
    Enums: { [_ in never]: never };
    CompositeTypes: { [_ in never]: never };
  };
};

export type Tables<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Row'];
export type TablesInsert<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Insert'];
export type TablesUpdate<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Update'];
