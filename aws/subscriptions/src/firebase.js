
const {
  SecretsManagerClient,
  GetSecretValueCommand,
} = require("@aws-sdk/client-secrets-manager");

const {
  initializeApp,
  getApps,
  getApp,
  cert,
} = require("firebase-admin/app");

const { getAuth } = require("firebase-admin/auth");
const { getFirestore: getAdminFirestore } =
  require("firebase-admin/firestore");

const secretsClient = new SecretsManagerClient({
  region: process.env.AWS_REGION || "us-east-2",
});

let initializationPromise;

async function initializeFirebase() {
  if (!initializationPromise) {
    initializationPromise = (async () => {
      const expectedProject = process.env.FIREBASE_PROJECT_ID;

      if (!expectedProject) {
        throw new Error("FIREBASE_PROJECT_ID is not configured");
      }

      const existingApp = getApps().find(
        (app) => app.name === "[DEFAULT]"
      );

      if (existingApp) {
        if (existingApp.options.projectId !== expectedProject) {
          throw new Error("Firebase project mismatch");
        }

        return getApp();
      }

      const secretId = process.env.FIREBASE_SECRET_ID;

      if (!secretId) {
        throw new Error("FIREBASE_SECRET_ID is not configured");
      }

      const response = await secretsClient.send(
        new GetSecretValueCommand({
          SecretId: secretId,
        })
      );

      if (!response.SecretString) {
        throw new Error("Firebase secret is empty");
      }

      const secret = JSON.parse(response.SecretString);

      let serviceAccount = secret.firebase_service_account;

      if (typeof serviceAccount === "string") {
        serviceAccount = JSON.parse(serviceAccount);
      }

      if (
        !serviceAccount ||
        typeof serviceAccount !== "object" ||
        !serviceAccount.project_id ||
        !serviceAccount.client_email ||
        !serviceAccount.private_key
      ) {
        throw new Error("Invalid Firebase service account");
      }

      if (serviceAccount.project_id !== expectedProject) {
        throw new Error("Firebase project mismatch");
      }

      return initializeApp({
        credential: cert(serviceAccount),
        projectId: expectedProject,
      });
    })().catch((error) => {
      initializationPromise = undefined;
      throw error;
    });
  }

  return initializationPromise;
}

async function verifyFirebaseUser(idToken) {
  if (!idToken || typeof idToken !== "string") {
    throw new Error("Missing Firebase ID token");
  }

  const app = await initializeFirebase();

  const decodedToken = await getAuth(app).verifyIdToken(
    idToken,
    true
  );

  return decodedToken.uid;
}

async function getFirestore() {
  const app = await initializeFirebase();
  return getAdminFirestore(app);
}

module.exports = {
  initializeFirebase,
  verifyFirebaseUser,
  getFirestore,
};
