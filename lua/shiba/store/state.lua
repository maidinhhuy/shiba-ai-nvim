-- Trạng thái Feature: <root>/<feature>/state.json (schema v1).
local fsio = require("shiba.store.fsio")

local M = {}

M.SCHEMA_VERSION = 1
M.STEPS = { "mockup", "prd", "design", "tasks", "harness", "acceptance" }
local STATUSES = {
  pending = true, working = true, awaiting_approval = true, approved = true, stale = true,
}

local function schema_err(detail)
  return nil, { code = "ESCHEMA", key = "error.state.schema", detail = detail }
end

local function is_map(t)
  return type(t) == "table" and (next(t) == nil or not vim.islist(t))
end

function M.validate(st)
  if type(st) ~= "table" then return schema_err("state must be an object") end
  if st.schema_version ~= M.SCHEMA_VERSION then
    return schema_err("unsupported schema_version: " .. vim.inspect(st.schema_version))
  end
  if type(st.project_id) ~= "string" then return schema_err("project_id must be a string") end
  if st.title ~= nil and type(st.title) ~= "string" then return schema_err("title must be a string") end
  if st.slug ~= nil and type(st.slug) ~= "string" then return schema_err("slug must be a string") end
  if st.created_at ~= nil and type(st.created_at) ~= "number" then
    return schema_err("created_at must be a number")
  end
  if not is_map(st.steps) then return schema_err("steps must be an object") end
  for name, step in pairs(st.steps) do
    if type(name) ~= "string" or type(step) ~= "table" then
      return schema_err("invalid step " .. tostring(name))
    end
    if type(step.status) ~= "string" or not STATUSES[step.status] then
      return schema_err("steps." .. name .. ".status invalid")
    end
    if step.fingerprint ~= nil and type(step.fingerprint) ~= "string" then
      return schema_err("steps." .. name .. ".fingerprint must be a string")
    end
    if step.approved_at ~= nil and type(step.approved_at) ~= "number" then
      return schema_err("steps." .. name .. ".approved_at must be a number")
    end
    if step.stale_reason ~= nil and step.stale_reason ~= "reopened" and step.stale_reason ~= "drift" then
      return schema_err("steps." .. name .. ".stale_reason invalid")
    end
  end
  if not is_map(st.waived) then return schema_err("waived must be an object") end
  return true
end

function M.new(project_id)
  local steps = {}
  for _, name in ipairs(M.STEPS) do steps[name] = { status = "pending" } end
  return { schema_version = M.SCHEMA_VERSION, project_id = project_id, steps = steps, waived = {} }
end

local function path_of(root, feature)
  return vim.fs.joinpath(root, feature, "state.json")
end

function M.load(root, feature)
  local data, e = fsio.read(path_of(root, feature))
  if not data then return nil, e end
  local ok, st = pcall(vim.json.decode, data, { luanil = { object = true, array = true } })
  if not ok then return schema_err("invalid JSON: " .. tostring(st)) end
  local valid, verr = M.validate(st)
  if not valid then return nil, verr end
  return st
end

function M.save(root, feature, st)
  local valid, verr = M.validate(st)
  if not valid then return nil, verr end
  local ok, json = pcall(vim.json.encode, st)
  if not ok then return schema_err("cannot encode: " .. tostring(json)) end
  return fsio.write_atomic(path_of(root, feature), json)
end

return M
