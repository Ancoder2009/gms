<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="gms_icon_white.png">
    <source media="(prefers-color-scheme: light)" srcset="gms_icon.png">
    <img alt="Fallback description of the image" src="light-mode-image.png">
  </picture>
</p>

# GMS
A multiplayer utility for Godot which stands for "Godot Multiplayer Something". I haven't figured out what the last part means yet.

## What it does?
It doesn't aim to replace Godot's high level MultiplayerAPI but insteads aims to complement it. It removes some boilerplate code that as well as allowing for different "transports" that wrap the Godot MultiplayerPeers
to be swapped out seamlessly as resources. Custom "transports" can be written to wrap other Godot MultiplayerPeers like Steam.

## Features
- A node to replace the boilerplate of establishing multiplayer connections
- A node that automatically holds a synchronized network clock
- A node that is used for automatic snapshot interpolation
- A node that handles the implementation of client prediction and server reconcilliation
- Prediction requires you to handle serialization to bytes so you can make it as bandwith optimized as you want.
&emsp;&emsp;![Custom Nodes](docs/custom_nodes.png)

## Usage
See [demos](./demos/)

![Custom Nodes](docs/custom_nodes.png)

## Usage
See [demos](./demos/)

## Notes
Using interpolation requires Godot's physics interpolation to be enabled to avoid choppy interpolation (physics runs and syncs at 60hz while rendering is 100hz).

Thanks to [@icons](https://github.com/Voxybuns/at-icons) (MIT License) for the custom node icons!