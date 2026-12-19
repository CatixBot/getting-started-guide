# 🚀 Getting started guide

This guide walks you through building your own [**CatixBot**](https://github.com/CatixBot) - very simple 4-legged robot for your experiments with kinematics 🦾 and computer vision 📷 (_the project is under development_)

## Choose your starting point

- [Run the simulation](#run-the-simulation) to try CatixBot and test algorithms
  on your workstation (software-in-the-loop, or SIL).
- [Build the robot](#build-the-robot) to assemble, configure, calibrate and
  walk with your own CatixBot. You can start here directly.

Start with [Install Docker](#install-docker) and [Prepare your workstation](#prepare-your-workstation),
then follow the path you chose.

## Install Docker

Start on your Linux workstation with X11 or XWayland for the Gazebo and
calibration windows. When setting up the physical robot later,
repeat these steps in the Raspberry Pi SSH terminal.

The setup script installs Docker, which builds and runs the CatixBot software
in containers. It supports 64-bit Ubuntu 22.04/24.04/26.04 and Debian 12/13
(including Raspberry Pi OS Lite). If Docker is already fully installed, the
script keeps the existing installation.

1. Install Git to download project repositories, then run the Docker setup.
   The example keeps the repositories together in `~/CatixBot`:
    ```bash
    sudo apt update
    sudo apt install -y git
    mkdir -p ~/CatixBot
    cd ~/CatixBot
    git clone https://github.com/CatixBot/getting-started-guide.git
    cd getting-started-guide
    sudo ./setup.sh
    ```
2. If `setup.sh` added your user to the `docker` group, start a new login
   session before running Docker. On the workstation, sign out and sign back
   in. On the Raspberry Pi, leave SSH with `exit` and reconnect.
3. Run the `hello-world` container on each machine where you installed Docker.
    ```bash
    docker run --rm hello-world
    ```
   If `hello-world` prints `Hello from Docker!`, Docker is ready on that machine.

For installation options and help, see the
[Docker environment instructions](https://github.com/CatixBot/docker-compose#docker-setup-and-troubleshooting).

## Prepare your workstation

Download the CatixBot launcher. It fetches the required project sources and
builds the software automatically when you run a command.

```bash
cd ~/CatixBot
git clone https://github.com/CatixBot/docker-compose.git
cd docker-compose
```

If you already have the repository, open `~/CatixBot/docker-compose` instead.
Run workstation commands in this directory throughout the guide.

## Run the simulation

In a workstation terminal, start Gazebo and keyboard control together.

```bash
./run.sh sim --keyboard
```

The first run downloads and builds the software. Wait for the robot to stand
and for the keyboard menu to appear in the terminal.

### Keyboard controls

Use the English keyboard layout and hold a movement key in the keyboard
terminal, with key repeat enabled.

| Key | Action |
| --- | --- |
| `i` | Walk forward |
| `,` | Walk backward |
| `j` | Turn left |
| `l` | Turn right |
| `k` | Stop and return to stand |

Releasing the key also requests a stop. The robot needs time to begin moving,
especially when turning, and to return to its standing pose. Wait for the
movement to finish before changing direction. The default gait moves slowly.
See the [locomotion instructions](https://github.com/CatixBot/KinematicsNode#control-with-cmd_vel)
for timing and speed settings.

Press `Ctrl+C` in the keyboard terminal. The launcher waits for locomotion
to finish stopping, then closes the simulation.

To inspect the joints, use the
[model preview](https://github.com/CatixBot/3d-printing-model#ros-2-model-preview)
or try [individual servo commands](https://github.com/CatixBot/node-servo-control#usage).

## Build the robot

Follow the steps below in order to go from printed parts to keyboard-controlled
walking on a physical CatixBot.

### Electronic components

1. Raspberry Pi equipped with Wi-Fi interface ([Raspberry Pi 3B or better](https://en.wikipedia.org/wiki/Raspberry_Pi#Model_comparison)) — runs the robot software and connects to the workstation
2. Monocular camera compatible with Raspberry Pi (optional) — captures images for computer vision (fisheye lenses are better for obstacle avoidance)
3. 8x MG90S servos — move the robot's eight joints
4. PCA9685 16-channel driver — generates control signals for the servos
5. MPU9250 IMU module (optional for walking) — provides motion data for estimating the robot's orientation
6. Two switching voltage regulators.
    - Servo regulator for the eight MG90S servos through PCA9685 `V+`.
    - Electronics regulator for the Raspberry Pi, MPU9250 and PCA9685 logic.
7. Power source — two Li-ion 18650 cells are used in the CatixBot design.

### Assemble robot

1. Print the [STL parts](https://github.com/CatixBot/3d-printing-model/tree/main/simulation/meshes).
2. Use the exploded view to assemble the four legs with their servos and
   screws. Mount the electronics on top of the body.
3. Connect the servos to PCA9685 channels 0–7 in the
   [servo order](https://github.com/CatixBot/node-servo-control#servo-order).
   The default software configuration uses the same numbers for servo indices
   and driver channels.

![Exploded CAD view of a CatixBot leg](https://raw.githubusercontent.com/CatixBot/3d-printing-model/2d323dfedfc75ae4743606090e345aea5f1e529e/docs/images/leg_assembly.png)

#### Power the electronics and servos

Check the output voltages of the servo regulator and the electronics
regulator before connecting the Raspberry Pi 3B, PCA9685 and MPU9250.
Disconnect power before wiring.

- **Servo regulator.** Connect its positive output to the PCA9685 screw
  terminal marked `V+` and its negative output to the adjacent `GND`.
  Set the voltage for the servos you have. TowerPro specifies 4.8 V for
  its MG90S. [MG90S specifications](https://towerpro.com.tw/product/mg90s-3/) ·
  [PCA9685 pinout](https://learn.adafruit.com/16-channel-pwm-servo-driver/pinouts)
- **Electronics regulator.** Supply the Pi 3B through its micro-USB power
  input. Raspberry Pi recommends 5.1 V and 2.5 A for the Pi 3. The MPU9250
  and the PCA9685 logic share the electronics regulator with the Pi 3B.
  Use Raspberry Pi pin 1 (3.3 V) for the PCA9685 `VCC` and for the
  MPU9250 power input if it accepts 3.3 V. If the MPU9250 breakout needs
  a different input voltage, derive that voltage from the electronics regulator.
  [Raspberry Pi power requirements](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#power-supply)

Connect the servo regulator ground, electronics regulator ground,
Raspberry Pi `GND`, PCA9685 `GND` and MPU9250 `GND` together.
Keep the regulators' positive outputs separate. Wire the servo regulator
directly to the PCA9685 `V+` and `GND` screw terminals so servo current
stays out of the Raspberry Pi power wiring.

#### Connect PCA9685 and MPU9250 to Raspberry Pi I2C

PCA9685 and MPU9250 share the Raspberry Pi's `SDA` and `SCL` lines.
Use 3.3 V logic on `SDA` and `SCL`, including the pull-ups on the PCA9685
and MPU9250 boards. The pin numbers below refer to the physical positions
on the Raspberry Pi's 40-pin header.
[Raspberry Pi header pinout](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#gpio-and-the-40-pin-header) ·
[PCA9685 wiring photo](https://learn.adafruit.com/adafruit-16-channel-servo-driver-with-raspberry-pi/hooking-it-up)

Run one wire from Raspberry Pi pin 3 (`SDA`) and split it to PCA9685 `SDA`
and MPU9250 `SDA`. Run another wire from pin 5 (`SCL`) and split it to
PCA9685 `SCL` and MPU9250 `SCL`. Use a separate breadboard row or a
one-to-two splitter for each signal.
[How I2C devices share a bus](https://learn.adafruit.com/working-with-i2c-devices/terminology)

| Pi pin | PCA9685 module | MPU9250 module |
| --- | --- | --- |
| 1 (3.3 V) | `VCC` for the controller logic | Power input, if rated for 3.3 V |
| 3 (SDA) | `SDA` | `SDA` on the main bus |
| 5 (SCL) | `SCL` | `SCL` on the main bus |
| 6 (GND) | `GND` | `GND` |

Use the labels on the PCA9685 and MPU9250 boards to identify their pins.
Check the signal, power and ground positions on the PCA9685 servo headers
before plugging in the MG90S servos.
The servo driver expects the PCA9685 at I2C address `0x40`. The MPU9250
uses `0x68` or `0x69` depending on how the module sets `AD0`.
[MPU9250 datasheet](https://invensense.tdk.com/wp-content/uploads/2015/02/PS-MPU-9250A-01-v1.1.pdf)

The camera and MPU9250 can be added later. The first servo movement uses
only the Raspberry Pi, PCA9685 and MG90S servos.

### Setup Raspberry Pi

#### Install Raspberry Pi OS Lite (64-bit)

_A dedicated Wi-Fi network lets all robots keep the same network settings wherever that network is deployed._

1. Insert SD card (at least 16Gb is recommended)
2. Install [Raspberry Pi Imager](https://www.raspberrypi.com/software/)
3. In Raspberry Pi Imager, select Raspberry Pi 3 and use the custom image option. On the
   [official downloads page](https://www.raspberrypi.com/software/operating-systems/),
   choose **Raspberry Pi OS Lite** under **Raspberry Pi OS (64-bit)** (Debian Trixie).
4. Write the image to the SD card. This replaces the card's contents; save any files you need first.
5. Download [user-data](Headless/user-data) for the robot's name and login,
   and [network-config](Headless/network-config) for its network settings
6. Set the hostname in [user-data](Headless/user-data): replace `01` in `catix-01`
   with your robot's serial number so that each robot has its own SSH name
7. Configure the Wi-Fi name, password and two-letter country code (`regulatory-domain`)
   in [network-config](Headless/network-config) for the network the robot will join
8. Before the Raspberry Pi's first boot, copy the edited `user-data` and
   `network-config` to the root of the SD card's boot partition, replacing
   the existing copies.
   Raspberry Pi OS labels the partition `bootfs`. Ubuntu images label it
   `system-boot`. Keep the existing `meta-data` file.

Raspberry Pi OS Lite (64-bit, Debian Trixie) uses
[cloud-init](https://www.raspberrypi.com/news/cloud-init-on-raspberry-pi-os/)
to read the hostname from `user-data` and the Wi-Fi settings from
`network-config` on first boot. The supplied `user-data` also enables SSH
and I2C for the PCA9685 and MPU9250, and disables automatic OS updates.
You can still update packages manually.

#### Connect to the robot

Insert the SD card into the Pi and power it on. Give the Pi time to finish
its first boot and restart automatically. Then open a terminal on your
workstation and connect.

```bash
ssh catix@catix-01.local
```

Replace `01` with your robot's serial number. The password is `catix`.
If the hostname is not found, use the IP address shown by your router.

In the Raspberry Pi's SSH terminal, check that the `catix` account can
read and write `/dev/i2c-1` before starting `servo_node`.

```bash
test -r /dev/i2c-1 && test -w /dev/i2c-1 && echo "I2C is ready"
```

Once you see `I2C is ready`, install Docker on the Raspberry Pi by following
[Install Docker](#install-docker) in the SSH terminal. Then continue below.

<details>
<summary>If I2C is missing or inaccessible</summary>

In the Pi's SSH terminal, run `sudo raspi-config`, enable I2C under
**Interface Options**, then reboot with `sudo reboot` and reconnect.
Editing `user-data` after first boot does not apply the configuration again.

If `/dev/i2c-1` exists but your login cannot access it, run
`sudo usermod -aG i2c "$USER"` on the Pi, then disconnect and reconnect over SSH.
Run the I2C check again before continuing.

</details>

### Start the robot

Stop Gazebo before using the physical robot. Keep the workstation and Raspberry
Pi on the same local network and use the same ROS domain (62 by default).

In the Raspberry Pi's SSH terminal, download the launcher and start the servo
node.

```bash
cd ~/CatixBot
git clone https://github.com/CatixBot/docker-compose.git
cd docker-compose
./run.sh robot
```

If you already downloaded `docker-compose` on the Pi, use the existing directory.
The first run builds the servo software. This mode starts the servo node for
calibration. Wait for `Servo backend: hardware` and leave the node running in
the SSH terminal.

### Calibrate the servos

Support the robot with its legs clear of the surface. In a desktop terminal on
**your workstation**, open the calibration tool.

```bash
./run.sh calibrate-servos
```

Follow the [calibration steps with screenshots](https://github.com/CatixBot/ServoCalibrationTool#servocalibrationtool)
for all eight MG90S servos. Match the servo indices to the physical joints and
use the model's zero position and angle directions. Click **Save on robot**
and wait for confirmation.

If the tool cannot reach the robot, see the
[connection check](https://github.com/CatixBot/docker-compose#on-the-robot).

### Start locomotion

After calibration, click **Drop All Channels** in ServoCalibrationTool and stop
the servo node with `Ctrl+C` in the Raspberry Pi's SSH terminal. Start the
complete control stack in that terminal.

```bash
./run.sh robot --locomotion
```

This builds and starts the servo node, kinematics, locomotion and velocity
command adapter on the Raspberry Pi using the lightweight container. The Pi
loads the saved calibration. Wait for `Servo backend: hardware` and leave the
stack running. The Raspberry Pi calculates and executes the gait locally.

### Check the first movement

Keep the body supported and [verify the saved calibration](https://github.com/CatixBot/ServoCalibrationTool#verify-saved-calibration-after-restart)
using ServoCalibrationTool before attempting to stand. Close ServoCalibrationTool
when done and leave the robot's control stack running on the Pi.

### Stand on four feet

With the robot supported and the legs clear, call the
[standing pose service](https://github.com/CatixBot/node-servo-control#standing-pose)
from the workstation. Wait for all eight joints to finish moving.
Check the pose before placing the robot on a flat surface.

### Walk and turn on the physical robot

With the robot standing and `./run.sh robot --locomotion` running on the
Raspberry Pi, open a workstation terminal in `docker-compose` and start keyboard
control at the initial speeds used in Gazebo tests.

```bash
./run.sh client ros2 run teleop_twist_keyboard teleop_twist_keyboard \
  --ros-args -p speed:=0.0004 -p turn:=0.008
```

Use the same [keyboard controls](#keyboard-controls) as in simulation. The
workstation sends velocity commands over Wi-Fi. All gait calculations and servo
control run on the Pi. If velocity commands cease, the Pi's local adapter
requests a stop automatically.

Check each movement with the body supported before trying it on the floor.
Start with short movements and wait for the stop before changing direction.
To finish, release the movement key or press `k` and wait for the robot to
stand. Close keyboard control with `Ctrl+C`. Support the body before stopping
the robot's control stack or disconnecting power.

For the next session, connect to the Pi over SSH, open `~/CatixBot/docker-compose`
and run `./run.sh robot --locomotion`. Then [stand on four feet](#stand-on-four-feet)
and start keyboard control on your workstation. The saved calibration loads automatically.

Walking, turning and stopping have been verified in Gazebo. Raspberry Pi 3B
client communication and calibration save and reload have also been checked.
Full calibration, standing and locomotion with physical PCA9685 and MG90S
servos still need verification on an assembled robot.
