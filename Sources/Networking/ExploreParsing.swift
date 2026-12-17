// Overview: Explore: parsing media out of Explore responses.
import Foundation
import UIKit
import CoreFoundation

extension MagnistraHomeService {


    static func exploreMediaIdentity(
        _ media: [String: Any]
    ) -> String? {
        if
            let value =
                stringValue(
                    media["pk"]
                ),
            !value.isEmpty
        {
            return value
        }

        if
            let value =
                stringValue(
                    media["id"]
                ),
            !value.isEmpty
        {
            return value
        }

        if
            let value =
                media["code"] as? String,
            !value.isEmpty
        {
            return value
        }

        return nil
    }

    static func exploreLooksLikeMedia(
        _ media: [String: Any]
    ) -> Bool {
        let hasIdentity =
            exploreMediaIdentity(
                media
            ) != nil

        let hasUser =
            media["user"]
                is [String: Any]

        let hasVisual =
            media["image_versions2"]
                is [String: Any] ||
            media["video_versions"]
                is [[String: Any]] ||
            media["carousel_media"]
                is [[String: Any]]

        return
            hasIdentity &&
            hasUser &&
            hasVisual
    }

    static func magnistraCollectSectionalMedia(
        _ sections: [Any],
        rows: inout [[String: Any]],
        seen: inout Set<String>
    ) -> Bool {
        let initialCount = rows.count
        for rawSection in sections {
            guard let section = rawSection as? [String: Any],
                  let content = section["layout_content"] as? [String: Any] else { continue }
            // Topical Explore sends regular grids and mixed clip/fill layouts.
            // Traverse only the layout container, not the root's clusters or metadata.
            collectExploreMedia(content, rows: &rows, seen: &seen)
        }
        return rows.count > initialCount
    }

    static func collectExploreMedia(
        _ value: Any,
        rows: inout [[String: Any]],
        seen: inout Set<String>,
        depth: Int = 0
    ) {
        guard depth < 16 else { return }
        if let array = value as? [Any] {
            for child in array {
                collectExploreMedia(child, rows: &rows, seen: &seen, depth: depth + 1)
            }
            return
        }
        guard let object = value as? [String: Any] else { return }
        if let media = object["media"] as? [String: Any] {
            if exploreLooksLikeMedia(media), let identity = exploreMediaIdentity(media),
               seen.insert(identity).inserted {
                rows.append(["media": media])
            }
            return
        }
        if exploreLooksLikeMedia(object), let identity = exploreMediaIdentity(object) {
            if seen.insert(identity).inserted { rows.append(["media": object]) }
            return
        }
        // Deterministic order for the observed layout shapes. Unknown metadata
        // is not a feed; never descend into arbitrary related media.
        for key in ["one_by_two_item", "two_by_two_item", "clips", "items", "medias", "fill_items"] {
            if let child = object[key] {
                collectExploreMedia(child, rows: &rows, seen: &seen, depth: depth + 1)
            }
        }
    }

    static func exploreRoot(
        maxID: String?
    ) throws -> [String: Any]
    {
        let networkStageStartedAt = MagnistraFeedTiming.now()
        defer { MagnistraFeedTiming.mark("EXPLORE", "ROOT_TOTAL", networkStageStartedAt) }

        let session =
            try loadSession()

        let pagination: (maxID: String, token: String)
        if let opaqueCursor = maxID {
            guard let decoded = exploreDecodeCursor(opaqueCursor) else {
                throw NSError(domain: "MagnistraExplore", code: 6404,
                    userInfo: [NSLocalizedDescriptionKey: "Explore pagination unavailable."])
            }
            pagination = decoded
        } else {
            pagination = ("", "")
        }

        guard
            let caPath =
                Bundle.main.path(
                    forResource:
                        "CACert",
                    ofType:
                        "pem"
                )
        else {
            throw NSError(
                domain:
                    "MagnistraExplore",
                code:
                    6400,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Explore unavailable."
                ]
            )
        }

        let curlCode:
            Int32 =
                caPath.withCString { ca in
                    session.userAgent
                        .withCString { ua in
                            session.language
                                .withCString { lang in
                                    session.cookieHeader
                                        .withCString { cookies in
                                            session.csrfToken
                                                .withCString { csrf in
                                                    pagination.maxID.withCString { maxCursor in
                                                        pagination.token.withCString { pagingToken in
                                                            Int32(magnistra_explore_fetch(
                                                                ca, ua, lang, cookies, csrf,
                                                                maxCursor, pagingToken))
                                                        }
                                                    }
                                                }
                                        }
                                }
                        }
                }

        let httpStatus =
            magnistra_explore_http_status()

        let tlsResult =
            magnistra_explore_tls_verify_result()

        let length =
            Int(
                magnistra_explore_body_length()
            )

        if
            curlCode == 0,
            httpStatus == 400,
            tlsResult == 0,
            length > 0,
            let body =
                magnistra_explore_body()
        {
            let data =
                Data(
                    bytes:
                        body,
                    count:
                        length
                )

            if
                let object =
                    try?
                        MagnistraJSONKit
                            .jsonObject(
                                with:
                                    data,
                                options:
                                    []
                            ),
                let errorRoot =
                    object as?
                        [String: Any],
                let spam =
                    errorRoot["spam"]
                        as? Bool,
                spam
            {
                throw NSError(
                    domain:
                        "MagnistraExplore",
                    code:
                        6401,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "Explore temporarily unavailable."
                    ]
                )
            }
        }

        guard
            curlCode == 0,
            httpStatus >= 200,
            httpStatus < 300,
            tlsResult == 0,
            length > 0,
            let body =
                magnistra_explore_body()
        else {
            throw NSError(
                domain:
                    "MagnistraExplore",
                code:
                    6402,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Explore unavailable."
                ]
            )
        }

        let data =
            Data(
                bytes:
                    body,
                count:
                    length
            )

        let jsonDecodeStartedAt = MagnistraFeedTiming.now()
        let object =
            try MagnistraJSONKit
                .jsonObject(
                    with:
                        data,
                    options:
                        []
                )
        MagnistraFeedTiming.mark("EXPLORE", "JSON_DECODE", jsonDecodeStartedAt)

        guard
            let root =
                object as?
                    [String: Any]
        else {
            throw NSError(
                domain:
                    "MagnistraExplore",
                code:
                    6403,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Explore unavailable."
                ]
            )
        }

        return root
    }

    static func reelsRoot(
        maxID: String?
    ) throws -> [String: Any]
    {
        let session =
            try loadSession()

        let cursor =
            maxID ?? ""

        guard
            let caPath =
                Bundle.main.path(
                    forResource:
                        "CACert",
                    ofType:
                        "pem"
                )
        else {
            throw NSError(
                domain:
                    "MagnistraExplore",
                code:
                    6400,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Explore unavailable."
                ]
            )
        }

        let curlCode:
            Int32 =
                caPath.withCString { ca in
                    session.userAgent
                        .withCString { ua in
                            session.language
                                .withCString { lang in
                                    session.cookieHeader
                                        .withCString { cookies in
                                            session.csrfToken
                                                .withCString { csrf in
                                                    cursor
                                                        .withCString { maxCursor in
                                                            Int32(
                                                                magnistra_reels_fetch(
                                                                    ca,
                                                                    ua,
                                                                    lang,
                                                                    cookies,
                                                                    csrf,
                                                                    maxCursor
                                                                )
                                                            )
                                                        }
                                                }
                                        }
                                }
                        }
                }

        let httpStatus =
            magnistra_reels_http_status()

        if httpStatus == 401 || httpStatus == 403 || httpStatus == 429 {
            throw NSError(domain: "MagnistraInstagramSafety",
                          code: Int(httpStatus),
                          userInfo: [NSLocalizedDescriptionKey:
                            "Instagram requires attention. Check the official website before retrying."])
        }

        let tlsResult =
            magnistra_reels_tls_verify_result()

        let length =
            Int(
                magnistra_reels_body_length()
            )

        if
            curlCode == 0,
            httpStatus == 400,
            tlsResult == 0,
            length > 0,
            let body =
                magnistra_reels_body()
        {
            let data =
                Data(
                    bytes:
                        body,
                    count:
                        length
                )

            if
                let object =
                    try?
                        MagnistraJSONKit
                            .jsonObject(
                                with:
                                    data,
                                options:
                                    []
                            ),
                let errorRoot =
                    object as?
                        [String: Any],
                let spam =
                    errorRoot["spam"]
                        as? Bool,
                spam
            {
                throw NSError(
                    domain:
                        "MagnistraExplore",
                    code:
                        6401,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "Explore temporarily unavailable."
                    ]
                )
            }
        }

        guard
            curlCode == 0,
            httpStatus >= 200,
            httpStatus < 300,
            tlsResult == 0,
            length > 0,
            let body =
                magnistra_reels_body()
        else {
            throw NSError(
                domain:
                    "MagnistraExplore",
                code:
                    6402,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Explore unavailable."
                ]
            )
        }

        let data =
            Data(
                bytes:
                    body,
                count:
                    length
            )

        let object =
            try MagnistraJSONKit
                .jsonObject(
                    with:
                        data,
                    options:
                        []
                )

        guard
            let root =
                object as?
                    [String: Any]
        else {
            throw NSError(
                domain:
                    "MagnistraExplore",
                code:
                    6403,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Explore unavailable."
                ]
            )
        }

        return root
    }
}
