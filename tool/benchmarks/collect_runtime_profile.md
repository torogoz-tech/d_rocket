# Runtime and battery collection

Run the same proof scenario workload on a physical device for the d_rocket and
baseline builds. Record device model, OS, battery level, screen state, network,
Flutter/Dart versions, build mode and duration. Capture startup, CPU, memory,
network requests and background wakeups with the platform profiler. Run each
scenario at least three times and report median and spread. Do not report a
battery advantage unless polling, retry policy, lifecycle transitions and
diagnostics settings are identical.
