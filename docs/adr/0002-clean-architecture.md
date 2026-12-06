# Feature-first clean architecture + SOLID

Status: accepted

## Decision
Each feature has domain (entities, ports, use cases), data (adapters) and presentation (Riverpod controllers, screens).

## Why
Use cases return Result and depend on ports (DIP). Adapters are swapped in providers.dart. Each class has one reason to change (SRP). New behaviour is added by new use cases or adapters (OCP). Tests run on domain and controllers without Flutter plugins.
