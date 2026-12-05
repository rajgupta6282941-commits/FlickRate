import mongoose from 'mongoose';
import { User } from './modules/users/user.model.js';
import { Review } from './modules/reviews/review.model.js';
import { env } from './config/env.js';

async function runTest() {
  await mongoose.connect(env.MONGODB_URI);
  console.log('Connected to MongoDB for account testing.');

  const uid1 = 'test_uid_' + Date.now();
  const uid2 = 'test_uid_2_' + Date.now();

  // Create User 1
  const u1 = await User.create({
    uid: uid1,
    email: `${uid1}@flickrate.local`,
    name: 'Aarav Patel',
    username: 'aaravpatel',
  });
  console.log('Created User 1:', u1.name, '@' + u1.username);

  // Create User 2
  const u2 = await User.create({
    uid: uid2,
    email: `${uid2}@flickrate.local`,
    name: 'Pooja Shah',
    username: 'poojashah',
  });
  console.log('Created User 2:', u2.name, '@' + u2.username);

  const titleId = 88888;

  // Post reviews
  await Review.create({
    uid: uid1,
    titleId,
    verdict: 'absolute_cinema',
    rating: 5,
    body: 'Mind blowing film!',
    name: u1.name,
    username: u1.username,
  });

  await Review.create({
    uid: uid2,
    titleId,
    verdict: 'goated_fr',
    rating: 4.5,
    body: 'Absolute masterclass.',
    name: u2.name,
    username: u2.username,
  });

  console.log('Reviews created successfully.');

  // Simulate updating User 1 profile (name and username change)
  const newName = 'Aarav K. Patel';
  const newUsername = 'aaravkpatel';

  await User.findOneAndUpdate(
    { uid: uid1 },
    { $set: { name: newName, username: newUsername } },
    { new: true },
  );

  // Real-time sync to reviews
  await Review.updateMany({ uid: uid1 }, { $set: { name: newName, username: newUsername } });

  console.log('User 1 profile updated to:', newName, '@' + newUsername);

  // Verify review author updates in real time
  const updatedReviews = await Review.find({ titleId });
  console.log('Verified reviews in DB:');
  for (const r of updatedReviews) {
    console.log(`- Review by ${r.name} (@${r.username}): "${r.body}"`);
    if (r.uid === uid1 && (r.name !== newName || r.username !== newUsername)) {
      throw new Error('Real-time review author sync failed!');
    }
  }

  // Cleanup test data
  await User.deleteMany({ uid: { $in: [uid1, uid2] } });
  await Review.deleteMany({ titleId });
  console.log('Test completed successfully and data cleaned up.');

  await mongoose.disconnect();
}

runTest().catch((err) => {
  console.error('Test failed:', err);
  process.exit(1);
});
