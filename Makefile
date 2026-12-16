.PHONY: ipa clean

ipa:
	bash scripts/build-on-mac.sh

clean:
	rm -rf build LiteTube.xcodeproj
