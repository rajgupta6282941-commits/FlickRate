import type { IUser } from './user.model.js';

export interface PublicUserReferenceDto {
  name: string;
  username: string;
  avatar: string;
  bio: string;
}

export interface PublicUserDto {
  name: string;
  username: string;
  bio: string;
  avatar: string;
  cover: string;
  favoriteGenres: string[];
  followersCount: number;
  followingCount: number;
  followers: PublicUserReferenceDto[];
  following: PublicUserReferenceDto[];
}

export interface SelfUserDto extends PublicUserDto {
  _id: string;
  uid: string;
  email: string;
  createdAt: Date;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function stringField(record: Record<string, unknown>, key: string): string {
  return typeof record[key] === 'string' ? record[key] : '';
}

export function toPublicUserReferenceDto(user: unknown): PublicUserReferenceDto {
  const record = isRecord(user) ? user : {};
  return {
    name: stringField(record, 'name'),
    username: stringField(record, 'username'),
    avatar: stringField(record, 'avatar'),
    bio: stringField(record, 'bio'),
  };
}

export function toPublicUserDto(user: IUser): PublicUserDto {
  const followers = user.followers ?? [];
  const following = user.following ?? [];

  return {
    name: user.name,
    username: user.username,
    bio: user.bio ?? '',
    avatar: user.avatar ?? '',
    cover: user.cover ?? '',
    favoriteGenres: user.favoriteGenres ?? [],
    followersCount: followers.length,
    followingCount: following.length,
    followers: followers.map(toPublicUserReferenceDto),
    following: following.map(toPublicUserReferenceDto),
  };
}

export function toPublicUserSummaryDto(
  user: Pick<IUser, 'name' | 'username' | 'avatar' | 'bio'>,
): Pick<PublicUserDto, 'name' | 'username' | 'avatar' | 'bio'> {
  return {
    name: user.name,
    username: user.username,
    avatar: user.avatar ?? '',
    bio: user.bio ?? '',
  };
}

export function toSelfUserDto(user: IUser): SelfUserDto {
  return {
    _id: user._id.toString(),
    uid: user.uid,
    email: user.email,
    ...toPublicUserDto(user),
    createdAt: user.createdAt,
  };
}
