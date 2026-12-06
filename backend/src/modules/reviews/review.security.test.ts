import type { Request, Response } from 'express';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { Review } from './review.model.js';
import { User } from '../users/user.model.js';
import {
  getReviewsByUsername,
  getTitleReviews,
  upsertReview,
} from './review.controller.js';
import { toPublicReviewDto } from './review.dto.js';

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

function makeReview() {
  return new Review({
    uid: 'private-review-firebase-uid',
    titleId: 123,
    verdict: 'goated_fr',
    rating: 4.5,
    body: 'A review body',
    containsSpoilers: false,
    name: 'Email Local Part',
    username: 'email-local-part',
    createdAt: new Date('2026-02-01T00:00:00.000Z'),
  });
}

afterEach(() => {
  vi.restoreAllMocks();
});

describe('public review privacy', () => {
  it('keeps review behavior while excluding UID and email from the public DTO', () => {
    const review = makeReview();
    const authorWithPrivateFields = {
      name: 'Public Author',
      username: 'public_author',
      avatar: 'https://example.test/avatar.png',
      uid: 'private-review-firebase-uid',
      email: 'private@example.test',
    };

    const result = toPublicReviewDto(review, authorWithPrivateFields);

    expect(result).toMatchObject({
      titleId: 123,
      verdict: 'goated_fr',
      rating: 4.5,
      body: 'A review body',
      containsSpoilers: false,
      name: 'Public Author',
      username: 'public_author',
      author: {
        name: 'Public Author',
        username: 'public_author',
        avatar: 'https://example.test/avatar.png',
      },
    });
    const serialized = JSON.stringify(result);
    expect(serialized).not.toContain('private-review-firebase-uid');
    expect(serialized).not.toContain('private@example.test');
    expect(result).not.toHaveProperty('uid');
    expect(result).not.toHaveProperty('email');
  });

  it('uses a neutral fallback instead of review snapshots or email local parts', () => {
    const review = makeReview();
    const result = toPublicReviewDto(review, {
      name: 'email-local-part',
      username: 'email-local-part',
      email: 'email-local-part@example.test',
    });

    expect(result.username).toBe('movie_fan');
    expect(result.name).toBe('movie_fan');
    expect(JSON.stringify(result)).not.toContain('email-local-part');
    expect(JSON.stringify(result)).not.toContain('private-review-firebase-uid');
  });

  it('sanitizes title-review endpoint results and preserves the reviews envelope', async () => {
    const review = makeReview();
    const reviewQuery = { sort: vi.fn().mockResolvedValue([review]) };
    vi.spyOn(Review, 'find').mockReturnValue(reviewQuery as never);
    const authorQuery = {
      select: vi.fn().mockReturnThis(),
      lean: vi.fn().mockResolvedValue({
        name: 'Public Author',
        username: 'public_author',
        avatar: '',
      }),
    };
    vi.spyOn(User, 'findOne').mockReturnValue(authorQuery as never);

    const response = makeResponse();
    const next = vi.fn();
    await getTitleReviews(
      { params: { titleId: '123' } } as unknown as Request,
      response.response,
      next,
    );

    expect(next).not.toHaveBeenCalled();
    expect(authorQuery.select).toHaveBeenCalledWith('name username avatar email');
    expect(response.statusCode).toBe(200);
    expect(response.body).toMatchObject({
      reviews: [
        {
          titleId: 123,
          verdict: 'goated_fr',
          rating: 4.5,
          body: 'A review body',
          author: { name: 'Public Author', username: 'public_author' },
        },
      ],
    });
    const serialized = JSON.stringify(response.body);
    expect(serialized).not.toContain('private-review-firebase-uid');
    expect(serialized).not.toContain('private@example.test');
  });

  it('sanitizes reviews-by-username endpoint results', async () => {
    const review = makeReview();
    const userQuery = {
      select: vi.fn().mockReturnThis(),
      lean: vi.fn().mockResolvedValue({
        uid: 'private-review-firebase-uid',
        name: 'Public Author',
        username: 'public_author',
        avatar: '',
        email: 'private@example.test',
      }),
    };
    vi.spyOn(User, 'findOne').mockReturnValue(userQuery as never);
    const reviewQuery = { sort: vi.fn().mockResolvedValue([review]) };
    vi.spyOn(Review, 'find').mockReturnValue(reviewQuery as never);

    const response = makeResponse();
    const next = vi.fn();
    await getReviewsByUsername(
      { params: { username: 'public_author' } } as unknown as Request,
      response.response,
      next,
    );

    expect(next).not.toHaveBeenCalled();
    expect(response.body).toMatchObject({
      reviews: [
        {
          titleId: 123,
          body: 'A review body',
          author: { username: 'public_author' },
        },
      ],
    });
    const serialized = JSON.stringify(response.body);
    expect(serialized).not.toContain('private-review-firebase-uid');
    expect(serialized).not.toContain('private@example.test');
  });

  it('creates a safe username instead of deriving one from an email local part', async () => {
    const createUser = vi
      .spyOn(User, 'create')
      .mockReturnValue(Promise.resolve({}) as never);
    vi.spyOn(User, 'findOne').mockReturnValue(Promise.resolve(null) as never);
    vi.spyOn(Review, 'findOneAndUpdate').mockReturnValue(
      Promise.resolve(makeReview()) as never,
    );

    const response = makeResponse();
    const next = vi.fn();
    await upsertReview(
      {
        user: { uid: 'account-a', email: 'account@example.test' },
        headers: { 'x-firebase-email': 'spoofed@example.test' },
        body: {
          titleId: 123,
          verdict: 'goated_fr',
          rating: 4.5,
          body: 'A review body',
          containsSpoilers: false,
        },
      } as never,
      response.response,
      next,
    );

    expect(next).not.toHaveBeenCalled();
    expect(createUser).toHaveBeenCalledOnce();
    expect(createUser).toHaveBeenCalledWith(
      expect.objectContaining({
        email: 'account@example.test',
        username: expect.stringMatching(/^movie_fan_[a-f0-9]{8}$/),
      }),
    );
    expect(createUser).not.toHaveBeenCalledWith(
      expect.objectContaining({ username: 'account' }),
    );
  });
});
