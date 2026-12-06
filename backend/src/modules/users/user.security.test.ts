import type { Request, Response } from 'express';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { firebaseAdmin } from '../../config/firebase.js';
import { requireAuth, type AuthenticatedRequest } from '../../middleware/auth.middleware.js';
import { Review } from '../reviews/review.model.js';
import { User } from './user.model.js';
import { getUserByUsername, updateMe } from './user.controller.js';

function makeResponse() {
  let statusCode = 200;
  let body: unknown;
  const response = {
    status(code: number) {
      statusCode = code;
      return this;
    },
    json(payload: unknown) {
      body = payload;
      return this;
    },
  };
  return {
    response: response as unknown as Response,
    get statusCode() {
      return statusCode;
    },
    get body() {
      return body;
    },
  };
}

function makeUser() {
  return {
    _id: { toString: () => 'mongo-internal-id' },
    __v: 4,
    uid: 'private-firebase-uid',
    email: 'private@example.test',
    passwordHash: 'private-password-hash',
    credential: 'private-credential',
    authMetadata: { provider: 'private-provider' },
    name: 'Public Name',
    username: 'public_name',
    bio: 'A public bio',
    avatar: 'https://example.test/avatar.png',
    cover: 'https://example.test/cover.png',
    favoriteGenres: ['Drama'],
    followers: [
      {
        _id: 'follower-internal-id',
        uid: 'private-follower-uid',
        email: 'follower@example.test',
        name: 'Follower',
        username: 'follower',
        avatar: '',
        bio: 'Follower bio',
      },
    ],
    following: [
      {
        _id: 'following-internal-id',
        uid: 'private-following-uid',
        email: 'following@example.test',
        name: 'Following',
        username: 'following',
        avatar: '',
        bio: 'Following bio',
      },
    ],
    createdAt: new Date('2026-01-01T00:00:00.000Z'),
  };
}

afterEach(() => {
  vi.restoreAllMocks();
});

describe('public user response privacy', () => {
  it('returns approved profile fields and counts without private or internal identifiers', async () => {
    const user = makeUser();
    const query = {
      select: vi.fn().mockReturnThis(),
      populate: vi.fn().mockResolvedValue(user),
    };
    vi.spyOn(User, 'findOne').mockReturnValue(query as never);

    const response = makeResponse();
    const next = vi.fn();
    await getUserByUsername(
      { params: { username: 'public_name' } } as unknown as Request,
      response.response,
      next,
    );

    expect(next).not.toHaveBeenCalled();
    expect(query.select).toHaveBeenCalledWith(
      'name username bio avatar cover favoriteGenres followers following',
    );
    expect(response.statusCode).toBe(200);
    expect(response.body).toEqual({
      user: {
        name: 'Public Name',
        username: 'public_name',
        bio: 'A public bio',
        avatar: 'https://example.test/avatar.png',
        cover: 'https://example.test/cover.png',
        favoriteGenres: ['Drama'],
        followersCount: 1,
        followingCount: 1,
        followers: [
          {
            name: 'Follower',
            username: 'follower',
            avatar: '',
            bio: 'Follower bio',
          },
        ],
        following: [
          {
            name: 'Following',
            username: 'following',
            avatar: '',
            bio: 'Following bio',
          },
        ],
      },
    });

    const serialized = JSON.stringify(response.body);
    expect(serialized).not.toContain('private-firebase-uid');
    expect(serialized).not.toContain('private@example.test');
    expect(serialized).not.toContain('mongo-internal-id');
    expect(serialized).not.toContain('__v');
    expect(serialized).not.toContain('private-password-hash');
    expect(serialized).not.toContain('private-credential');
    expect(serialized).not.toContain('private-provider');
  });
});

describe('protected profile update authentication', () => {
  it('rejects a missing Bearer token before profile update', async () => {
    const request = {
      headers: {},
      body: { name: 'Changed' },
    } as AuthenticatedRequest;
    const response = makeResponse();
    const next = vi.fn();

    await requireAuth(request, response.response, next);

    expect(response.statusCode).toBe(401);
    expect(next).not.toHaveBeenCalled();
  });

  it('rejects an invalid Firebase ID token', async () => {
    vi.spyOn(firebaseAdmin, 'verifyIdToken').mockRejectedValue(
      new Error('invalid token'),
    );
    const request = {
      headers: { authorization: 'Bearer invalid-id-token' },
      body: { name: 'Changed' },
    } as AuthenticatedRequest;
    const response = makeResponse();
    const next = vi.fn();

    await requireAuth(request, response.response, next);

    expect(response.statusCode).toBe(401);
    expect(next).not.toHaveBeenCalled();
  });

  it('updates the authenticated profile using the verified token UID', async () => {
    expect(process.env.NODE_ENV).toBe('test');
    vi.spyOn(firebaseAdmin, 'verifyIdToken').mockResolvedValue({
      uid: 'account-a',
    } as never);
    const user = { ...makeUser(), name: 'Updated Name' };
    const findOneAndUpdate = vi
      .spyOn(User, 'findOneAndUpdate')
      .mockReturnValue(Promise.resolve(user) as never);
    vi.spyOn(Review, 'updateMany').mockReturnValue(
      Promise.resolve({ acknowledged: true, modifiedCount: 0 }) as never,
    );

    const request = {
      headers: { authorization: 'Bearer valid-id-token' },
      body: { name: 'Updated Name', uid: 'account-b' },
      params: {},
      query: {},
    } as unknown as AuthenticatedRequest;
    const response = makeResponse();
    const next = vi.fn();

    await requireAuth(request, response.response, next);
    expect(next).toHaveBeenCalledOnce();
    await updateMe(request, response.response, next);

    expect(findOneAndUpdate).toHaveBeenCalledWith(
      { uid: 'account-a' },
      { $set: { name: 'Updated Name' } },
      { new: true },
    );
    expect(response.statusCode).toBe(200);
    expect(response.body).toMatchObject({
      user: {
        name: 'Updated Name',
        username: 'public_name',
        email: 'private@example.test',
      },
    });
  });
});
