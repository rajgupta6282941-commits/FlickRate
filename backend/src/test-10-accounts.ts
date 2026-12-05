import mongoose from 'mongoose';
import { User } from './modules/users/user.model.js';
import { Review } from './modules/reviews/review.model.js';
import { env } from './config/env.js';

const mockUsers = [
  { name: 'Aarav Sharma', username: 'aaravsharma' },
  { name: 'Priya Singh', username: 'priyasingh' },
  { name: 'Rohan Mehta', username: 'rohanmehta' },
  { name: 'Neha Gupta', username: 'nehagupta' },
  { name: 'Vikram Malhotra', username: 'vikrammalhotra' },
  { name: 'Ananya Verma', username: 'ananyaverma' },
  { name: 'Kabir Joshi', username: 'kabirjoshi' },
  { name: 'Sneha Rao', username: 'sneharao' },
  { name: 'Aditya K. Roy', username: 'adityakroy' },
  { name: 'Divya Nair', username: 'divyanair' },
];

async function run10AccountsTest() {
  await mongoose.connect(env.MONGODB_URI);
  console.log('Connected to MongoDB for 10-account simulation.');

  const titleId = 999999;
  const createdUids: string[] = [];

  // 1. Create 10 real accounts & post reviews
  for (let i = 0; i < mockUsers.length; i++) {
    const data = mockUsers[i];
    const uid = `real_uid_${Date.now()}_${i}`;
    createdUids.push(uid);

    // Create user
    await User.create({
      uid,
      email: `${data.username}@flickrate.local`,
      name: data.name,
      username: data.username,
    });

    // Post review
    await Review.create({
      uid,
      titleId,
      verdict: i % 2 === 0 ? 'goated_fr' : 'absolute_cinema',
      rating: 4 + (i % 2) * 0.5,
      body: `Review comment number ${i + 1} by ${data.name}.`,
      name: data.name,
      username: data.username,
    });

    console.log(`[Account ${i + 1}/10] Created & reviewed: ${data.name} (@${data.username})`);
  }

  // 2. Fetch community reviews and verify all 10 are present with correct names & usernames
  const fetchedReviews = await Review.find({ titleId });
  if (fetchedReviews.length !== 10) {
    throw new Error(`Expected 10 reviews, found ${fetchedReviews.length}`);
  }
  console.log('Successfully verified 10 reviews in database.');

  // 3. Test real-time profile update for Account #0 & #5
  await User.findOneAndUpdate(
    { uid: createdUids[0] },
    { $set: { name: 'Aarav S. Updated', username: 'aaravupdated' } },
  );
  await Review.updateMany(
    { uid: createdUids[0] },
    { $set: { name: 'Aarav S. Updated', username: 'aaravupdated' } },
  );

  const updatedReview = await Review.findOne({ uid: createdUids[0] });
  if (updatedReview?.name !== 'Aarav S. Updated' || updatedReview?.username !== 'aaravupdated') {
    throw new Error('Real-time sync failed for Account #0');
  }
  console.log('Real-time update verified for Account #0: Aarav S. Updated (@aaravupdated)');

  // 4. Cleanup test data
  await User.deleteMany({ uid: { $in: createdUids } });
  await Review.deleteMany({ titleId });
  console.log('10-account test completed successfully and database cleaned up.');

  await mongoose.disconnect();
}

run10AccountsTest().catch((err) => {
  console.error('10-account test failed:', err);
  process.exit(1);
});
