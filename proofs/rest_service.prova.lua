--- Render-verification suite for the Dotnet REST service archetype: each persistence variant lays
--- out correctly and is fully rendered, the hollow (None) rendering stays hollow, and every resource
--- library renders a project that builds and whose tests pass (the render proof).
---
--- Each test covers a claim in docs/design/rendering.md; `prova attest` holds every claim to a proof
--- that ran, and `prova specs backfill` holds every proof here to a claim.
---
--- Every rendering comes from `p6m.spec{}` + `p6m.render` — the shape harness — so the paths this
--- file expects are BUILT from the same identity the archetype was answered with, never spelled by
--- hand. A hand-spelled path list is how a scaffold file outlived the entity it was named for.
---
--- The BEHAVIORAL bar — CRUD through the production image, the platform env contract, health/
--- metrics/structured logs, both name shapes — lives in proofs/standards.prova.lua, which also owns
--- S10 CI parity. No host toolchain is invoked here (S8b).

local p6m = require("p6m")

local DOC = "docs/design/rendering.md#"

local function spec_for(persistence)
  return p6m.spec{
    language = "dotnet", shape = "full", transport = "rest",
    project = "example-service", entity = "example", solution = "acme-platform",
    persistence = persistence, registry = "ghcr.io/acme",
  }
end

local function paths(s)
  -- The .NET project directory and every type in it follow the identity: `ProjectName` names the
  -- csproj and the solution, `EntityName` the scaffold entity the persistence variant adds.
  local P = s.id.ProjectName
  local E = s.id.EntityName
  return {
    base = {
      P .. ".sln",
      "Directory.Build.props",
      P .. "/" .. P .. ".csproj",
      P .. "/Program.cs",
      P .. "/Settings.cs",
      P .. "/appsettings.json",
      P .. ".Tests/" .. P .. ".Tests.csproj",
      ".dockerignore",
      ".platform/docker/local/Dockerfile",
      ".platform/docker/prd/Dockerfile",
    },
    scaffold = {
      P .. "/Domain/" .. E .. "Entity.cs",
      P .. "/Resources/Persistence.cs",
      P .. "/Resources/Persistence.Entities.cs",
      P .. "/Api/" .. E .. "Routes.cs",
    },
  }
end

for _, persistence in ipairs({ "PostgreSQL", "MySQL" }) do
  local s = spec_for(persistence)
  local f = paths(s)

  local expected = {}
  for _, x in ipairs(f.base) do expected[#expected + 1] = x end
  for _, x in ipairs(f.scaffold) do expected[#expected + 1] = x end

  archetect.verify{
    name = s.label,
    source = ".",
    answers = s.answers,
    project_dir = s.project_dir,
    expected_files = expected,
    yaml_globs = { ".platform/kubernetes/**/*.yaml" },
    covers = {
      layout = DOC .. "persistence-layout",
      fully_rendered = DOC .. "fully-rendered",
      yaml = DOC .. "manifests-parse",
    },
  }
end

-- The hollow rendering stays hollow: no persistence, no scaffold files.
local none = spec_for("None")
local none_paths = paths(none)
local none_project = p6m.render(none)

archetect.verify(none_project, {
  name = none.label,
  project_dir = none.project_dir,
  expected_files = none_paths.base,
  absent_files = none_paths.scaffold,
  yaml_globs = { ".platform/kubernetes/**/*.yaml" },
  covers = {
    layout = DOC .. "hollow-stays-hollow",
    fully_rendered = DOC .. "fully-rendered",
    yaml = DOC .. "manifests-parse",
  },
})

-- Containerized compile proof for the hollow variant (S8b): the persistence variants compile
-- inside the standards SUT image builds; None never boots there, so prove it compiles by building
-- its production image — build success IS the compile check, no boot needed.
prova.group(none.label .. ":image", { requires = { "docker" } }, function(g)
  g:test("production image builds from a clean render", { covers = DOC .. "hollow-image-builds" },
    function(t)
    local root = t:use(none_project):dir(none.project_dir)
    local image = docker.build{
      context = root.path,
      dockerfile = ".platform/docker/prd/Dockerfile",
    }
    t:expect(image, "built image"):never():is_nil()
    end)
end)

-- The render proof: every resource library, compiled, built and tested (S8b, docker only). The persistence variants above boot in the standards SUT,
-- but cache, messaging and object storage are never selected there, so nothing else proves that
-- dotnet-resource-{redis,kafka,pulsar,s3,azure-blob} render code that compiles against the packages
-- the csproj pulls in. Kafka and Pulsar both render Resources/Messaging.cs, so two renders cover all
-- seven libraries: each selects every resource it can. Its production image build is the compile
-- check, and the project's own CI command path (restore, build, test) runs its tests. Distinct project names keep their render fixtures apart (the label names the dir).
local FULL_RESOURCES = {
  { project = "kafka-service",  persistence = "PostgreSQL", messaging = "Kafka",  access = "produce" },
  { project = "pulsar-service", persistence = "MySQL",      messaging = "Pulsar", access = "consume" },
}
for _, v in ipairs(FULL_RESOURCES) do
  local s = p6m.spec{
    language = "dotnet", shape = "full", transport = "rest",
    project = v.project, entity = "example", solution = "acme-platform",
    persistence = v.persistence, cache = "Redis", messaging = v.messaging,
    messaging_access = v.access, registry = "ghcr.io/acme",
    answers = { object_storage = { "S3", "Azure Blob" } }, required = {},
  }
  local P = s.id.ProjectName
  local project = p6m.render(s)

  archetect.verify(project, {
    name = s.label .. ":resources",
    project_dir = s.project_dir,
    expected_files = {
      P .. "/Resources/Persistence.cs",
      P .. "/Resources/Cache.cs",
      P .. "/Resources/Messaging.cs",
      P .. "/Resources/StorageS3.cs",
      P .. "/Resources/StorageAzure.cs",
    },
    -- Only these renders write the cache, messaging and object-storage manifest sections.
    yaml_globs = { ".platform/kubernetes/**/*.yaml" },
    covers = {
      layout = DOC .. "every-resource-library-renders",
      fully_rendered = DOC .. "fully-rendered",
      yaml = DOC .. "manifests-parse",
    },
  })

  local with = v.persistence .. ", Redis, " .. v.messaging .. ", S3 and Azure Blob"
  prova.group(s.label .. ":resources-image", { requires = { "docker" } }, function(g)
    g:test("production image builds with " .. with,
      { covers = DOC .. "every-resource-library-builds" }, function(t)
      local root = t:use(project):dir(s.project_dir)
      local image = docker.build{
        context = root.path,
        dockerfile = ".platform/docker/prd/Dockerfile",
      }
      t:expect(image, "built image"):never():is_nil()
    end)

    -- The project's own CI command path (p6m.ci.stacks.dotnet: restore, build Release, test), on a
    -- fresh clone in the toolchain image: each command is a RUN layer, so the build succeeding IS
    -- the tests passing.
    g:test("the project's CI commands, its tests included, succeed with " .. with,
      { covers = DOC .. "every-resource-library-tests-pass" }, function(t)
      local root = t:use(project):dir(s.project_dir).path
      local dockerfile = ".prova-render-proof-ci.Dockerfile"
      local f = assert(io.open(root .. "/" .. dockerfile, "w"))
      f:write(p6m.ci.dockerfile(p6m.ci.stacks.dotnet))
      f:close()
      local image = docker.build{ context = root, dockerfile = dockerfile }
      t:expect(image, "CI-parity image (each CI command is a RUN layer)"):never():is_nil()
    end)
  end)
end
