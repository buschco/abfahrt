xcode:
	xed ./ios/abfahrt.xcodeproj

format:
	swift format -i ./ios/**/*.swift

data:
	rm -rf vgn &&\
		mkdir vgn  &&\
		cd vgn &&\
		wget https://www.vgn.de/opendata/GTFS.zip &&\
		unzip GTFS.zip &&\
		cd -
