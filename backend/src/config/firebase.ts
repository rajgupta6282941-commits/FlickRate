import { applicationDefault, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';

const defaultApp = getApps().find((app) => app.name === '[DEFAULT]')
  ?? initializeApp({ credential: applicationDefault() });

export const firebaseAdmin = getAuth(defaultApp);
