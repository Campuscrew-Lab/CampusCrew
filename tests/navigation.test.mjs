import assert from "node:assert/strict";
import test from "node:test";
import { pageFromPath, pageHref, routeId } from "../src/features/book-one/navigation.ts";

const id = "12345678-1234-1234-1234-123456789abc";

test("task-runner links use the new URLs and existing shared links still resolve", () => {
  assert.equal(pageHref("Find task runners"), "/task-runners");
  assert.equal(pageHref("Task runner profile", id), `/task-runners/${id}`);
  for (const prefix of ["/task-runners", "/providers"]) {
    assert.equal(pageFromPath(prefix), "Find task runners");
    assert.equal(pageFromPath(`${prefix}/${id}`), "Task runner profile");
    assert.equal(routeId(`${prefix}/${id}`), id);
  }
  assert.equal(pageFromPath("/providers-other"), "Home");
  assert.equal(pageFromPath("/me/bookings/" + id), "Bookings");
});
