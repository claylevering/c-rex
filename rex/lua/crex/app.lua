-- What a panel can learn about the Rex app someone used on it, and ask of it.
-- Rex tells only a method who called it, so a key that needs this has to be a method with a key.
local M = {}

-- rex send-key and rex block call connect as "cli". An app has a person at it.
function M.is_person(ctx)
  local found = ctx and ctx.client_id and rex.call("client.inspect", { client_id = ctx.client_id })
  return found and (found.client.info or {}).kind == "app"
end

-- Shows a session in the app that asked. Returns what went wrong, if anything did.
function M.show(ctx, session_id, window_id)
  local done, err = rex.call("client.perform", {
    client_id = ctx.client_id, action = "session.select",
    args = { session_id = session_id, window_id = window_id }, timeout_ms = 3000,
  })
  if not done then return err end
end

return M
