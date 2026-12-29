# DynamicOperations

[![Nightly](https://github.com/voron-simulations/arma3-dynops/actions/workflows/nightly.yml/badge.svg)](https://github.com/voron-simulations/arma3-dynops/actions/workflows/nightly.yml)

Mission generation framework for ArmA 3. Aims to provide a set of scripts/modules which create convincing mission background in form of AI population

## Components

- **Location detection** - settlement detection from building positions, exposed to SQF as data and as `Location` objects. See [`docs/locations.md`](docs/locations.md).
- **Population** - budget-driven allocation of AI groups over faction-owned locations, computed in the extension and spawned from SQF. See [`docs/population.md`](docs/population.md).
- **Objectives** - keeps a number of tasks active for BLUFOR at enemy-owned locations: destroy an asset, eliminate a commander, retrieve intel. See [`docs/objectives.md`](docs/objectives.md).
- **Mission template** - `DynOps_Tanoa`, a coop mission for up to 8 CTRG players in which CSAT holds Tanoa's towns, airfields and bases and Syndikat the countryside, with objectives turned on. The release archive has it packed under `mpmissions`; copy or link the PBO into the server's own `mpmissions` folder. Players need Apex, but not this mod.

Design decisions are recorded in [`adr/`](adr/).
