# Server changes needed for the iOS app

The iOS app calls these routes on `https://fmt-backend-new.onrender.com`. On 29 December 2026 the
server didn't have them, so don't release the iOS build that uses them until they are live. Razorpay
routes stay as they are for Android.

Every route needs `Authorization: Bearer <token>`, the token the app already uses. Take the user
from the token, never from the request body. Success is a 2xx status with `{"success": true}`.
Errors are 4xx or 5xx with `{"success": false, "message": "..."}`.

## 1. Confirm an Apple payment: `POST /api/iap/apple/verify`

```json
{ "userId": "...", "productId": "...", "transactionId": "...", "signedTransaction": "<JWS from StoreKit 2>" }
```

| Product ID | Unlocks |
| --- | --- |
| `com.nikhilnectar.findmytutor.pro` | Beginners plan, 30 days ("Find My Tutor Premium", ₹49; not the Pro plan) |
| `com.nikhilnectar.findmytutor.plan.growth` | Growth plan, 30 days |
| `com.nikhilnectar.findmytutor.plan.pro` | Pro plan, 30 days |
| `com.nikhilnectar.findmytutor.portfoliopass` | Portfolio Pass, 1 month |

`userId` is only there for convenience. Reject the request if it isn't the user from the token.

1. Verify `signedTransaction` with Apple's `@apple/app-store-server-library` package
   (`SignedDataVerifier`). Use bundle ID `com.nikhilnectar.findmytutor` and App Store app ID
   `6755203370`. Accept both Production and Sandbox: TestFlight and App Review pay in Sandbox.
2. Use only values from the verified transaction: `productId`, `transactionId`, `appAccountToken`,
   `revocationDate`. Reject it if it was revoked.
3. `appAccountToken` is the buyer's user ID with eight zeros in front, written as a UUID. Remove the
   dashes and the first eight characters to get the user ID, and reject it if it isn't the signed-in
   user.
4. Store `transactionId` with a unique index. If it was already used by this user, return success
   without adding time. The app sends a payment again until it gets success.
5. Apply the same plan or pass that a verified Razorpay payment applies, then return:

```json
{ "success": true, "planTier": "growth" }
```

`planTier` is only needed for plans. Also handle App Store Server Notifications for `REFUND`, to
remove access that Apple has refunded.

## 2. Delete the account: `DELETE /api/auth/account`

Delete the signed-in user's profile, Space, uploaded files, verification documents, chats or their
messages, requests, alerts and push token, and make existing tokens stop working. Keep only what the
law requires, such as payment records.

## 3. Report a user: `POST /api/moderation/reports`

```json
{ "reportedUserId": "...", "reason": "Spam or scam", "context": "chat", "contextId": "<chat ID>" }
```

`context` is `chat`, `space` or `profile`. `contextId` is optional. Save the report and alert an
admin. The app tells people that reports are reviewed within 24 hours, so someone must do that.

## 4. Block users

- `PUT /api/moderation/blocks/:userId` blocks a user. Repeating it is not an error.
- `DELETE /api/moderation/blocks/:userId` unblocks.
- `GET /api/moderation/blocks` returns
  `{"success": true, "blocked": [{"userId": "...", "name": "..."}]}`.

The server must also stop messages in both directions (HTTP and socket), and leave blocked users out
of search, nearby lists, requests, Spaces, chats and notifications for both people.
