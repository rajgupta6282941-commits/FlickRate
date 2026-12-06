import type { IReview } from './review.model.js';

export interface PublicReviewAuthorDto {
  name: string;
  username: string;
  avatar: string;
}

export interface PublicReviewDto {
  titleId: number;
  verdict: string;
  rating: number;
  body: string;
  containsSpoilers: boolean;
  name: string;
  username: string;
  createdAt: Date;
  author: PublicReviewAuthorDto;
}

export interface PublicReviewAuthorSource {
  name?: string;
  username?: string;
  avatar?: string;
  email?: string;
}

function isPublicValue(value: string | undefined, email?: string): value is string {
  const normalized = value?.trim();
  if (!normalized || normalized.includes('@')) return false;
  const lower = normalized.toLowerCase();
  const emailLocalPart = email?.split('@')[0]?.trim().toLowerCase();
  if (emailLocalPart && lower === emailLocalPart) return false;
  return ![
    'user',
    'cinephile',
    'movie enthusiast',
    'film fanatic',
  ].includes(lower) && !lower.startsWith('user_');
}

export function toPublicReviewDto(
  review: IReview,
  user?: PublicReviewAuthorSource | null,
): PublicReviewDto {
  const author = toPublicReviewAuthorDto(user);

  return {
    titleId: review.titleId,
    verdict: review.verdict,
    rating: review.rating,
    body: review.body ?? '',
    containsSpoilers: review.containsSpoilers,
    name: author.name,
    username: author.username,
    createdAt: review.createdAt,
    author,
  };
}

export function toPublicReviewAuthorDto(
  user?: PublicReviewAuthorSource | null,
): PublicReviewAuthorDto {
  const username = isPublicValue(user?.username, user?.email)
    ? user.username.trim()
    : 'movie_fan';
  const name = isPublicValue(user?.name, user?.email)
    ? user.name.trim()
    : username;
  const avatar = user?.avatar ?? '';

  return {
    name,
    username,
    avatar,
  };
}
