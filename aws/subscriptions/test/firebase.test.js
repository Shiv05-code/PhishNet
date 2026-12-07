
const test = require("node:test");
const assert = require("node:assert/strict");

const {
  initializeApp,
  deleteApp,
} = require("firebase-admin/app");

const {
  initializeFirebase,
  verifyFirebaseUser,
} = require("../src/firebase");

test("Firebase initializes and rejects an invalid ID token", async () => {
  const previousProject = process.env.FIREBASE_PROJECT_ID;
  process.env.FIREBASE_PROJECT_ID = "demo-phishnet";

  const app = initializeApp({
    projectId: "demo-phishnet",
  });

  try {
    const initialized = await initializeFirebase();

    assert.equal(initialized, app);
    assert.equal(initialized.options.projectId, "demo-phishnet");

    await assert.rejects(
      () => verifyFirebaseUser("invalid-test-token"),
      { code: "auth/argument-error" }
    );
  } finally {
    await deleteApp(app);

    if (previousProject === undefined) {
      delete process.env.FIREBASE_PROJECT_ID;
    } else {
      process.env.FIREBASE_PROJECT_ID = previousProject;
    }
  }
});
