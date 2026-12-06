import admin from 'firebase-admin';

const adminApp = admin as any;

if (!adminApp.apps.length) {
  try {
    adminApp.initializeApp({
      credential: adminApp.credential.applicationDefault(),
    });
  } catch (error) {
    adminApp.initializeApp();
  }
}

export const firebaseAdmin = admin;
