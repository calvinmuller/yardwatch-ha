# Yardwatch Gateway

The Yardwatch Gateway watches your Cameras, sends what moves while the Home is Armed to Yardwatch, and
tells Home Assistant about it. This add-on runs the Gateway on your Home Assistant, instead of on a
Yardwatch box.

## Setting it up

1. Start the add-on, and open **Yardwatch** in the sidebar.
2. Enter the Claim Code from the Yardwatch Console (**Cameras**, then **Add a Gateway**).
3. Add each Camera with the code on its sticker. The Cameras must be on the same network as Home
   Assistant.
4. Press **Finish**. The Gateway is running, and starts with Home Assistant from now on.

To add a Camera later, open **Yardwatch** in the sidebar again.

## Home Assistant

If Home Assistant has the **Mosquitto broker** add-on, the Gateway uses it by itself: the Home's
Cameras, Armed state and Escalations show in Home Assistant under MQTT, with nothing to type in. The
Console's Home Assistant page says that the add-on is connected. What is set on that page is not used
by this Gateway.

## What it needs

- A 64-bit Home Assistant OS or Supervised install (amd64 or aarch64, such as a Raspberry Pi 4 or 5).
- The Cameras on the same network, and UDP out to Yardwatch (the router allows it unless told not to).
- Memory for the last minute of each Camera: about 15 MB a Camera.

The add-on uses the host's network, and adds a WireGuard interface (`yw0`) to it while it runs: that is
how Yardwatch reaches the Gateway for Live View, with no ports opened on the router.

## Updates

Home Assistant updates the add-on, like any other. Yardwatch can't send this Gateway its Releases.
