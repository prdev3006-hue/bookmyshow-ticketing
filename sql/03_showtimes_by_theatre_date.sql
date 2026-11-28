USE bookmyshow_ticketing;

-- P2: all showtimes at a theatre during a local calendar date.
-- Parameters: @theatre_id and @local_show_date (DATE).
-- Requires MySQL timezone tables to be loaded for CONVERT_TZ named zones.
SET @theatre_id = 1;
SET @local_show_date = '2026-12-01';

SELECT
  th.theatre_id,
  th.name AS theatre_name,
  DATE(CONVERT_TZ(s.starts_at_utc, '+00:00', th.timezone)) AS show_date,
  m.movie_id,
  m.title AS movie_title,
  s.show_id,
  sc.screen_name,
  s.language,
  s.format,
  CONVERT_TZ(s.starts_at_utc, '+00:00', th.timezone) AS show_starts_at_local,
  CONVERT_TZ(s.ends_at_utc, '+00:00', th.timezone) AS show_ends_at_local
FROM theatres AS th
JOIN screens AS sc ON sc.theatre_id = th.theatre_id
JOIN shows AS s ON s.screen_id = sc.screen_id
JOIN movies AS m ON m.movie_id = s.movie_id
WHERE th.theatre_id = @theatre_id
  AND s.starts_at_utc >= CONVERT_TZ(CONCAT(@local_show_date, ' 00:00:00'), th.timezone, '+00:00')
  AND s.starts_at_utc <  CONVERT_TZ(CONCAT(DATE_ADD(@local_show_date, INTERVAL 1 DAY), ' 00:00:00'), th.timezone, '+00:00')
ORDER BY s.starts_at_utc, sc.screen_name, m.title;
