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

With **Activity** on in the Console, each Camera also has **Person seen**, **Vehicle seen** and
**Animal seen**, with the latest picture of each, for what was on your property, whether the Home is
Armed or not:

- A sensor goes off 2 minutes after somebody was last seen moving. That doesn't mean that nobody is
  there: somebody who sits still isn't seen.
- They come some seconds after the movement, and can be wrong, as a dog can look like a person at
  night. Don't let them open a gate or disarm anything.
- The street is left out, once you have drawn it as a Zone of the Camera.
- Whoever can read the broker can see them. Turning Activity off takes the pictures from the broker, but
  not copies that your automations saved or sent on.

Each gate and garage door that you marked "tell me if it's left open" in a Camera's Zones, and showed
Yardwatch shut, has a sensor that says **Open** or **Closed**, with since when. It goes by sight: it is some
seconds late, it can miss a short opening, and it can be wrong. Don't let it lock or arm anything.

Each **Routine** that you gave **Tell Home Assistant** is an event of the Gateway, by the Routine's name,
each time that it runs: with what started it, when, and at which Camera. Begin an automation from it to
switch on a light, for instance. One that would come more than 2 minutes late isn't sent. It goes by
sight too: don't let it open, lock or disarm anything.

## Live video on a dashboard

While Home Assistant is connected, each Camera has a **Live video address** under its device's
diagnostics. To show a Camera on a dashboard:

1. Copy that address.
2. In **Settings**, **Devices & services**, add the integration **Generic Camera**, and paste the address
   as the stream source. If it asks for the RTSP transport protocol, choose TCP.
3. Add the new camera to a dashboard with a Picture entity card, with its camera view on **live**.

- The address works only on the computer that runs Home Assistant. Treat it as a password: whoever has it
  there can watch.
- It has the Camera's sound, if audio is on in the Camera's own app. Whoever watches can hear people talk
  nearby, so think of your visitors and neighbours. Yardwatch's detection doesn't use the sound.
- Most Ezviz Cameras send H.265, which some browsers can't play.
- The Camera sends this video only while somebody watches.

## What it needs

- A 64-bit Home Assistant OS or Supervised install (amd64 or aarch64, such as a Raspberry Pi 4 or 5).
- The Cameras on the same network, and UDP out to Yardwatch (the router allows it unless told not to).
- Memory for the last minute of each Camera: about 15 MB a Camera.

The add-on uses the host's network, and adds a WireGuard interface (`yw0`) to it while it runs: that is
how Yardwatch reaches the Gateway for Live View, with no ports opened on the router.

## Updates

Home Assistant updates the add-on, like any other. Yardwatch can't send this Gateway its Releases.
