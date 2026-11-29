# iPerf iOS [![iOS](https://github.com/ndfred/iperf-ios/actions/workflows/ios.yml/badge.svg?branch=master)](https://github.com/ndfred/iperf-ios/actions/workflows/ios.yml)

Run an [iPerf3](https://software.es.net/iperf/) client on your iPhone or iPad, including reverse mode and multiple stream selection:

<img src="Screenshot.png" alt="Screenshot" width="375">

## Download

Download on the [App Store](https://apps.apple.com/us/app/iperf-3-wifi-speed-test/id1462260546) or [install a CI build](https://ndfred.github.io/iperf-ios/install.html) (only works for registered devices).

## Why?

The [original UniFi forum thread](https://community.ubnt.com/t5/UniFi-Wireless/Help-test-a-new-open-source-iPerf-3-iOS-app/td-p/2774321) shares there are a few iPerf3 apps available, but none of them used a recent iPerf version, I experienced a few crashes and wanted a more straightforward UX. Plus it is fun to build a new app from scratch.

What you should expect from this iPerf app:

* **tiny**: the binary is only 194 KB!
* **modern**: based on the latest stable [iPerf 3 codebase](https://github.com/esnet/iperf/tags)
* **reliable**: tested myself and with the community, App Store crashes addressed, goal is to make this super solid
* **fast**: after instrumentation it has no memory leaks that I could see, the vast majority of the CPU is going to system calls and not the app's code, and the bandwidth test is using a high priority background thread to utilize the second CPU core while the other one drives the UI
* **simple**: see the screenshot, the UI is really simple (if not bare bones) and maps straight to iPerf parameters
* **free and open source**: no surprises, you can look at the source code which is what I use to build the app

## Contributing

Please send a pull request or [open an issue](https://github.com/ndfred/iperf-ios/issues), contributions are welcome! Translations and app / icon design contributions are welcome too.

Open the project in Xcode to build it. If a new version of iPerf comes out, edit and run [`sync.sh`](sync.sh) to pull the changes from [upstream](https://github.com/esnet/iperf).

See [the wishlist](https://github.com/ndfred/iperf-ios/issues?q=is%3Aissue+is%3Aopen+label%3Aenhancement) for many more features I'd like to add.
