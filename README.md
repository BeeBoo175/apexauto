# ApexAuto

A used-car dealership platform for Malaysia, where buyers shop for inspected cars and staff run the dealership behind them. I built the Next.js site, the .NET API and the PostgreSQL database behind them, and you can try it in the [live demo](https://apexauto-two.vercel.app).

This is a portfolio project. It is not a real dealership, the demo data is invented, and it claims no regulatory certification.

## What it does

Buyers can browse cars with photos and itemised pricing, hold one for 48 hours with a deposit, book test drives and sell their own car through a trade-in appointment. Their account page tracks appointments and purchases and holds their sale documents.

Staff take a car from trade-in intake through a 210-point workshop inspection and repairs to a listing, a sale and handover. They also have test drives, a shared work calendar, account administration and settings. Managers get a view of where stock is waiting, how sales are moving and who can take more work. It ranks nobody and sets no targets.

There are six roles: customer, sales agent, workshop technician, branch manager, general manager and administrator. Sales agents, technicians and branch managers are limited to their branch, the general manager sees every branch, and the administrator manages accounts, settings and promotions but has no operational access. The demo's API sleeps when idle, so the first visit after a quiet spell can take a while.

## How it works

The public site and the staff dashboard work on one vehicle record. The price, condition and availability a buyer sees are the ones staff recorded, and each change is tied to the person and branch that made it, so moving or deactivating a staff member never rewrites history. Sale documents are generated as PDFs that are never edited, and a correction makes a new version. Money is in MYR with exact decimals, and dates follow Malaysian calendar days.

The browser talks to a Next.js server, which talks to a .NET API with PostgreSQL behind it. The API checks every permission and branch scope itself, so hiding a button is never the only check. Photos sit in a private S3-compatible bucket and are served only through the API. Deposits are simulated by default and can go through Billplz instead, and email goes through an outbox so a failed send is retried. The hosted demo runs the site on Vercel, the API on Render and photos on Backblaze B2, with Billplz in sandbox mode. I have run sandbox deposits and refunds, but I have not seen a live payout or a server callback.

## What is in here

| Folder | What it does |
| --- | --- |
| `frontend/src/app/(public)` | The catalogue, vehicle pages, selling, accounts and guides |
| `frontend/src/app/dashboard` | The staff workspaces |
| `frontend/tests` | Playwright browser journeys and contract checks |
| `backend/src/Dealership.Api` | The endpoints, configuration and startup |
| `backend/src/Dealership.Application` | The use cases and the interfaces they depend on |
| `backend/src/Dealership.Domain` | The rules for vehicles, intake, inspections, sales and accounts |
| `backend/src/Dealership.Infrastructure` | The database and migrations, photo storage, mail, PDFs and payments |
| `backend/tests` | The unit and integration tests |
| `backend/tools/DevelopmentFixtures` | The command that seeds demo data |
| `backend/tools/BrowserJourneys` | Runs browser journeys against throwaway databases |

## Run it

You need Node.js 22 or newer, the .NET 10 SDK and Docker. Copy `.env.example` to `.env`, set `ASPNETCORE_ENVIRONMENT` to `Development` and fill in the required values. The database password must match the one in the connection string, the JWT secret needs at least 32 characters, and the storage settings point at the local S3Mock on port 9090.

```sh
docker compose up -d database s3
dotnet tool restore
dotnet ef database update --project backend/src/Dealership.Infrastructure --startup-project backend/src/Dealership.Api
dotnet run --project backend/tools/DevelopmentFixtures --configuration Release -- seed
dotnet run --project backend/src/Dealership.Api
```

Then start the site in a second terminal.

```sh
cd frontend
npm install
npm run dev
```

Open http://localhost:3000. The login page lists a sample account for each role. The API never migrates or seeds on its own, and the seed command only runs against a local database. The full seed uses Wikimedia photos, so prepare that media cache from the attribution manifest first, or use `seed-accounts` in place of `seed` for just the branches and accounts.

To read emails locally, run `docker compose --profile mail up -d mailpit`, turn on loopback mail in `.env` and open http://localhost:8025. To try Billplz, use sandbox keys and set the `Billplz__` values, including a public address that Billplz can reach.

## Test it

```sh
dotnet test backend/tests/Dealership.UnitTests -c Release
dotnet test backend/tests/Dealership.IntegrationTests -c Release --filter "Category!=SeedPipeline"
```

The integration tests need PostgreSQL and S3Mock running. They make their own throwaway databases and buckets and leave your development data alone. The `SeedPipeline` tests are slow and only matter when the demo data changes. In `frontend`, `npm run lint` and `npm run format:check` check the site.

## Data and credits

The demo accounts, vehicle records and sales are made up. Vehicle photos come from Wikimedia Commons under their own licences, with attributions in the fixture manifest. Icons are from Bootstrap Icons and Tabler Icons, and their licences are in `frontend/public/icons`.
