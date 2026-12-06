# AIT — Firebase Backend Setup Guide

This directory contains the Firebase Cloud Functions implementation for AIT Desktop.

## Firebase Architecture

- **Local-First Security:** Windows desktop automation runs strictly locally on your machine.
- **API Security:** The Anthropic Claude API key is stored server-side in Firebase Secret Manager, never in client source code.
- **Cloud Proxy:** Firebase Cloud Function `claudeProxy` forwards requests securely to Anthropic.
- **Optional Task History Backup:** Tasks are logged in Cloud Firestore when enabled.

## Deployment Instructions

### 1. Initialize Firebase CLI
```bash
npm install -g firebase-tools
firebase login
firebase init functions
```

### 2. Set Claude API Secret Key
```bash
firebase functions:secrets:set CLAUDE_API_KEY
```

### 3. Deploy Functions
```bash
cd functions
npm install
firebase deploy --only functions
```

## Firestore Security Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /task_history/{taskId} {
      allow read, write: if true; // Single-user local app restriction
    }
    match /user_settings/{document=**} {
      allow read, write: if true;
    }
  }
}
```
