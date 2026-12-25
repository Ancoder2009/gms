# GMS

## What is it?
A multiplayer utility for Godot which stands for "Godot Multiplayer Something". I haven't figured out what the last part means yet.
It doesn't aim to replace Godot's high level MultiplayerAPI but insteads aims to complement it. It removes some boilerplate code that
I hate writing over and over again for every project as well as allowing for different "transports" that wrap the Godot MultiplayerPeers
to be swapped out seamlessly as resources. Custom "transports" can be written to wrap other Godot MultiplayerPeers like Steam.

## Notes
Using interpolation requires Godot's physics interpolation to be enabled to avoid choppy interpolation (physics runs and syncs at 60hz while rendering is 100hz).