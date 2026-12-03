import Foundation

enum RadioStations {
    static let all: [RadioStation] = [
        RadioStation(
            name: "Radio Paradise",
            detail: "Main Mix · FLAC",
            url: "https://stream.radioparadise.com/flac",
            group: "Hi-Res",
            isHiRes: true
        ),
        RadioStation(
            name: "Radio Paradise Mellow",
            detail: "Mellow Mix · FLAC",
            url: "https://stream.radioparadise.com/mellow-flac",
            group: "Hi-Res",
            isHiRes: true
        ),
        RadioStation(
            name: "Radio Paradise Rock",
            detail: "Rock Mix · FLAC",
            url: "https://stream.radioparadise.com/rock-flac",
            group: "Hi-Res",
            isHiRes: true
        ),
        RadioStation(
            name: "SomaFM Groove Salad",
            detail: "Downtempo & ambient",
            url: "https://ice1.somafm.com/groovesalad-128-mp3",
            group: "Chill"
        ),
        RadioStation(
            name: "SomaFM Drone Zone",
            detail: "Atmospheric textures",
            url: "https://ice1.somafm.com/dronezone-128-mp3",
            group: "Chill"
        ),
        RadioStation(
            name: "SomaFM Lush",
            detail: "Vocal chill",
            url: "https://ice1.somafm.com/lush-128-mp3",
            group: "Chill"
        ),
        RadioStation(
            name: "SomaFM Deep Space One",
            detail: "Deep ambient",
            url: "https://ice1.somafm.com/deepspaceone-128-mp3",
            group: "Chill"
        ),
        RadioStation(
            name: "SomaFM Secret Agent",
            detail: "Cinematic spy jazz",
            url: "https://ice1.somafm.com/secretagent-128-mp3",
            group: "Chill"
        ),
        RadioStation(
            name: "Nightride FM",
            detail: "Synthwave · AAC",
            url: "https://stream.nightride.fm/nightride.m4a",
            group: "Electronic"
        ),
        RadioStation(
            name: "Nightride Synthwave",
            detail: "Retro electro",
            url: "https://stream.nightride.fm/synthwave.m4a",
            group: "Electronic"
        ),
        RadioStation(
            name: "Radio Record",
            detail: "Dance · AAC",
            url: "https://radiorecord.hostingradio.ru/rr96.aacp",
            group: "Electronic"
        ),
        RadioStation(
            name: "Record Deep",
            detail: "Deep house",
            url: "https://radiorecord.hostingradio.ru/deep96.aacp",
            group: "Electronic"
        ),
        RadioStation(
            name: "Европа Плюс",
            detail: "Популярная музыка",
            url: "https://ep128.hostingradio.ru:8030/ep128",
            group: "Русское"
        ),
        RadioStation(
            name: "FIP",
            detail: "Eclectic · France",
            url: "https://icecast.radiofrance.fr/fip-midfi.mp3",
            group: "World"
        )
    ]

    static var groups: [String] {
        var seen: [String] = []
        for station in all where !seen.contains(station.group) {
            seen.append(station.group)
        }
        return seen
    }
}
