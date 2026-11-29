// Ponto de entrada dos serviços Supabase do FitPlan.
export * as auth from './auth';
export * as chat from './chat';
export * as exercises from './exercises';
export * as plans from './plans';
export * as profile from './profile';
export * as progress from './progress';
export * as ranking from './ranking';
export * as runs from './runs';
export * as sports from './sports';
export * as storage from './storage';
export * as sync from './sync';
export { getSupabase, isConfigured, isNetworkError, type FitPlanClient } from './client';
