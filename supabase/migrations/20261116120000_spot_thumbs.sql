-- Thumbnails, 16 Nov 2026.
--
-- The team page drew every card from the full upload, 1440 pixels a side, two
-- files a spot. The app now uploads a small copy beside each photo,
-- `..._spot_thumb.jpg` and `..._selfie_thumb.jpg`, and the cards read those.
-- No column: the name says which photo a thumbnail belongs to, and a spot
-- posted before this has none, the card falls back to the full photo.
--
-- A thumbnail is served exactly when its photo is: through a live spot of my
-- crew that names the photo, gate included (20261116110000_feed_gate.sql).

ALTER POLICY "spots_storage_select" ON "storage"."objects"
    USING (
        "bucket_id" = 'spots'::"text"
        AND (
            "owner" = "auth"."uid"()
            OR EXISTS (
                SELECT 1 FROM "public"."spots" "s"
                 WHERE "s"."player_id" IN (SELECT "public"."crew_ids"())
                   AND NOT "s"."archived"
                   AND "s"."player_id" = "objects"."owner"
                   AND (
                       "s"."photo_url" = "objects"."name"
                       OR "s"."selfie_url" = "objects"."name"
                       OR (
                           "right"("objects"."name", 10) = '_thumb.jpg'
                           AND (
                               "s"."photo_url" = "left"("objects"."name", "length"("objects"."name") - 10) || '.jpg'
                               OR "s"."selfie_url" = "left"("objects"."name", "length"("objects"."name") - 10) || '.jpg'
                           )
                       )
                   )
            )
            OR (
                "right"("name", 11) = '_teaser.jpg'
                AND "owner" IN (SELECT "public"."crew_ids"())
            )
        )
    );
