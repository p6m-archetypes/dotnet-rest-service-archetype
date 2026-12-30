# What this archetype renders

This archetype renders an ASP.NET Core 9 REST service using Minimal APIs, with a test project, CI workflows and platform manifests. This page
states what every render guarantees. Each claim below is an anchor that a proof in
`proofs/rest_service.prova.lua` covers, and CI runs `prova attest` (every claim proven) and
`prova specs backfill` (every proof backed by a claim).

The platform standards the rendered service meets at runtime (CRUD through the production image,
the environment contract, health, metrics, structured logs, CI parity) are the
`prova-p6m-standards` package's claims, held by `proofs/standards.prova.lua`. They aren't restated
here.

## Layout

<!-- claim: persistence-layout -->
Answering PostgreSQL or MySQL for persistence renders the base project and the entity scaffold: the
domain entity, the persistence resource that registers it, and the API routes named for the entity. Every path follows
the project and entity names answered, never a fixed literal.

<!-- claim: hollow-stays-hollow -->
Answering None for persistence renders the base project and no entity scaffold: no domain entity,
no persistence resource and no API routes.

## A clean render

<!-- claim: fully-rendered -->
No template marker survives a render, in any file or path.

<!-- claim: manifests-parse -->
Every Kubernetes manifest the render places under `.platform/kubernetes` parses as YAML.

<!-- claim: hollow-image-builds -->
The hollow render (persistence None) builds its production image, which compiles it. The
persistence variants build theirs in the standards suite, which boots them; the hollow one never
boots there.

## The render proof: every resource library

The archetype composes seven resource libraries: `dotnet-resource-postgresql`, `-mysql`, `-redis`,
`-kafka`, `-pulsar`, `-s3` and `-azure-blob`. Kafka and Pulsar both render the messaging resource,
so two renders select every library between them: PostgreSQL, Redis, Kafka, S3 and Azure Blob, and
MySQL, Redis, Pulsar, S3 and Azure Blob.

<!-- claim: every-resource-library-renders -->
A render with every resource library selected lays out each library's code: the persistence,
cache and messaging resources, and the S3 and Azure Blob storage resources.

<!-- claim: every-resource-library-builds -->
A render with every resource library selected builds its production image. The image build
compiles the service, so a library that renders code its packages don't satisfy fails it.

<!-- claim: every-resource-library-tests-pass -->
A render with every resource library selected passes its own CI command path on a fresh clone:
`dotnet restore`, `dotnet build` in Release, and the project's `dotnet test` suite.
