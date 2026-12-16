import assert from 'node:assert/strict';
import { test } from 'node:test';
import { categoryOf, pushAllowed } from '../../src/notify';

const notice = (type: string, roomId: string | null = 'r1') => ({ type, title: 't', body: 'b', roomId });

test('notification categories', () => {
  assert.equal(categoryOf('split_created'), 'requests');
  assert.equal(categoryOf('share_marked'), 'payments');
  assert.equal(categoryOf('reminder'), 'reminders');
  assert.equal(categoryOf('comment'), 'comments');
  assert.equal(categoryOf('monthly_summary'), 'summary');
  assert.equal(categoryOf('invite'), 'room');
});

test('push respects switches and muted rooms; room events always go out', () => {
  assert.equal(pushAllowed(undefined, notice('split_created')), true);
  assert.equal(pushAllowed({ notifyPrefs: { requests: false } }, notice('split_created')), false);
  assert.equal(pushAllowed({ notifyPrefs: { requests: false } }, notice('share_marked')), true);
  assert.equal(pushAllowed({ mutedRooms: ['r1'] }, notice('comment')), false);
  assert.equal(pushAllowed({ mutedRooms: ['r1'] }, notice('comment', 'r2')), true);
  assert.equal(pushAllowed({ mutedRooms: ['r1'], notifyPrefs: { room: false } }, notice('join_request')), true);
});
