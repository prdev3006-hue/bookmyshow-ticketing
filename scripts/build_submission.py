from pathlib import Path
import sys

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import mm
from reportlab.platypus import (
    BaseDocTemplate, PageTemplate, Frame, Paragraph, Spacer, PageBreak,
    Table, TableStyle, Preformatted, KeepTogether, LongTable,
)

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "output" / "pdf" / "bookmyshow-ticketing-database-design.pdf"
NAVY = colors.HexColor("#10243A")
BLUE = colors.HexColor("#176B87")
PALE = colors.HexColor("#EAF3F6")
INK = colors.HexColor("#233344")
MUTED = colors.HexColor("#637589")

styles = getSampleStyleSheet()
styles.add(ParagraphStyle(name="CoverTitle", parent=styles["Title"], fontName="Helvetica-Bold", fontSize=26, leading=31, textColor=NAVY, alignment=TA_LEFT, spaceAfter=12))
styles.add(ParagraphStyle(name="Deck", parent=styles["Normal"], fontName="Helvetica", fontSize=12, leading=18, textColor=MUTED, spaceAfter=10))
styles.add(ParagraphStyle(name="H1x", parent=styles["Heading1"], fontName="Helvetica-Bold", fontSize=18, leading=23, textColor=NAVY, spaceBefore=5, spaceAfter=9, keepWithNext=True))
styles.add(ParagraphStyle(name="H2x", parent=styles["Heading2"], fontName="Helvetica-Bold", fontSize=11, leading=14, textColor=BLUE, spaceBefore=7, spaceAfter=4, keepWithNext=True))
styles.add(ParagraphStyle(name="Bodyx", parent=styles["BodyText"], fontName="Helvetica", fontSize=8.8, leading=13, textColor=INK, spaceAfter=6))
styles.add(ParagraphStyle(name="Smallx", parent=styles["BodyText"], fontName="Helvetica", fontSize=7.5, leading=10, textColor=INK, spaceAfter=2))
styles.add(ParagraphStyle(name="Cellx", parent=styles["BodyText"], fontName="Helvetica", fontSize=7, leading=9, textColor=INK))
styles.add(ParagraphStyle(name="CodeTitle", parent=styles["Heading2"], fontName="Helvetica-Bold", fontSize=10, leading=13, textColor=BLUE, spaceBefore=6, spaceAfter=5, keepWithNext=True))

class Report(BaseDocTemplate):
    def __init__(self, path):
        super().__init__(str(path), pagesize=A4, leftMargin=17*mm, rightMargin=17*mm, topMargin=18*mm, bottomMargin=17*mm, title="BookMyShow Ticketing Database Design", author="Database Design Submission")
        frame = Frame(self.leftMargin, self.bottomMargin, self.width, self.height, id="normal")
        self.addPageTemplates(PageTemplate(id="all", frames=frame, onPage=self.decorate))
    def decorate(self, canvas, doc):
        canvas.saveState()
        if doc.page > 1:
            canvas.setStrokeColor(colors.HexColor("#D9E3E9"))
            canvas.line(17*mm, A4[1]-12*mm, A4[0]-17*mm, A4[1]-12*mm)
            canvas.setFont("Helvetica", 7)
            canvas.setFillColor(MUTED)
            canvas.drawString(17*mm, A4[1]-9*mm, "BOOKMYSHOW  /  TICKETING DATABASE DESIGN")
        canvas.setStrokeColor(colors.HexColor("#D9E3E9"))
        canvas.line(17*mm, 12*mm, A4[0]-17*mm, 12*mm)
        canvas.setFont("Helvetica", 7)
        canvas.setFillColor(MUTED)
        canvas.drawString(17*mm, 8*mm, "MySQL 8.0+  |  InnoDB  |  UTC timestamps")
        canvas.drawRightString(A4[0]-17*mm, 8*mm, f"{doc.page}")
        canvas.restoreState()

def para(text, style="Bodyx"):
    return Paragraph(text, styles[style])

def make_table(rows, widths, header=True):
    converted=[]
    for ri,row in enumerate(rows):
        converted.append([x if isinstance(x, (Paragraph,)) else para(str(x), "Cellx") for x in row])
    t=LongTable(converted, colWidths=widths, repeatRows=1 if header else 0, hAlign="LEFT")
    commands=[("VALIGN",(0,0),(-1,-1),"TOP"),("LEFTPADDING",(0,0),(-1,-1),5),("RIGHTPADDING",(0,0),(-1,-1),5),("TOPPADDING",(0,0),(-1,-1),4),("BOTTOMPADDING",(0,0),(-1,-1),4),("GRID",(0,0),(-1,-1),0.35,colors.HexColor("#D8E2E8")),("ROWBACKGROUNDS",(0,1 if header else 0),(-1,-1),[colors.white,colors.HexColor("#F5F8FA")])]
    if header:
        commands += [("BACKGROUND",(0,0),(-1,0),PALE),("TEXTCOLOR",(0,0),(-1,0),INK)]
        for c in range(len(rows[0])):
            converted[0][c]=Paragraph(str(rows[0][c]), ParagraphStyle("th", parent=styles["Cellx"], textColor=INK, fontName="Helvetica-Bold"))
    t.setStyle(TableStyle(commands))
    return t

story=[]
story += [Spacer(1,25*mm), para("DATABASE DESIGN<br/>SUBMISSION", "Smallx"), Spacer(1,5*mm), para("BookMyShow<br/>Ticketing Backend", "CoverTitle"), para("Normalized MySQL schema for theatre schedules, seat inventory, timed holds, bookings, payments, and idempotent webhook processing.", "Deck"), Spacer(1,6*mm)]
story.append(Table([[para("P1  /  ENTITY MODEL + EXECUTABLE DDL", "Smallx")],[para("P2  /  THEATRE SHOWTIMES BY LOCAL DATE", "Smallx")],[para("CONCURRENCY  /  ROW LOCKS + EXPIRING HOLDS", "Smallx")]], colWidths=[170*mm], style=TableStyle([("BACKGROUND",(0,0),(-1,-1),PALE),("BOX",(0,0),(-1,-1),0.6,colors.HexColor("#C7DCE4")),("LINEBELOW",(0,0),(-1,-2),0.4,colors.white),("LEFTPADDING",(0,0),(-1,-1),9),("TOPPADDING",(0,0),(-1,-1),8),("BOTTOMPADDING",(0,0),(-1,-1),8)])))
story += [Spacer(1,10*mm), para("Scenario", "H2x"), para("A customer selects one of the next seven dates for a theatre, then browses every movie show and its start time for that date. Thousands of customers may compete for the same seats, so the database must enforce one active owner per show-seat and safely expire holds.", "Bodyx"), para("Design decisions", "H2x"), para("MySQL 8.0+ with InnoDB is the durable authority. Show times and hold expiry instants are stored in UTC. Theatre IANA timezones are used to calculate local date boundaries and format display times. A row lock serializes buyers for the same inventory row; unique constraints provide final integrity protection.", "Bodyx"), PageBreak()]

story += [para("1. Entity model", "H1x"), para("The model separates reusable venue, movie, and customer facts from show-specific inventory and booking facts. Each show-seat row is the single serialization point for that seat at that show.", "Bodyx")]
entities=[
    ["Table", "Attributes (PK = primary key; FK = foreign key)", "Example row"],
    ["users", "• user_id BIGINT; email VARCHAR(254) UNIQUE; full_name VARCHAR(160); created_at DATETIME(6)", "1 • asha@example.com • Asha Mehta"],
    ["theatres", "• theatre_id; name; address_line; city; timezone (IANA)", "1 • PVR Orion • Bengaluru • Asia/Kolkata"],
    ["screens", "• screen_id; → theatre_id; screen_name; UNIQUE(theatre_id, screen_name)", "1 • theatre 1 • Audi 1"],
    ["seat_categories", "• category_id; category_name UNIQUE; description", "1 • Classic • Standard seats"],
    ["seats", "• seat_id; → screen_id; → category_id; row_label; seat_number; UNIQUE(screen,row,number)", "1 • screen 1 • Classic • A1"],
    ["movies", "• movie_id; title; runtime_minutes; certificate", "1 • The Last Monsoon • 142 min • UA"],
    ["shows", "• show_id; → screen_id; → movie_id; starts_at_utc; ends_at_utc; language; format", "101 • screen 1 • movie 1 • 09:00 local"],
    ["show_seats", "• show_seat_id; → show_id; → seat_id; price; status; hold_token; hold_expires_at_utc; → booking_id; UNIQUE(show,seat)", "1002 • show 101 • seat 2 • INR 150 • AVAILABLE"],
    ["bookings", "• booking_id; → user_id; → show_id; booking_reference UNIQUE; status; currency; total_amount; timestamps", "501 • user 1 • show 101 • CONFIRMED • INR 360"],
    ["booking_seats", "• → booking_id + show_seat_id composite PK; price_at_booking; UNIQUE(show_seat_id)", "501 • inventory 1001 • INR 150"],
    ["payments", "• payment_id; → booking_id; provider; provider_payment_id; status; amount; currency; UNIQUE(provider,payment)", "701 • booking 501 • ExamplePay • SUCCEEDED • INR 360"],
    ["payment_webhook_events", "• webhook_event_id; provider; provider_event_id; event_type; payload JSON; processing_status; timestamps; UNIQUE(provider,event)", "ExamplePay • evt_001 • payment.succeeded • PROCESSED"],
]
story.append(make_table(entities,[29*mm,91*mm,50*mm]))
story += [Spacer(1,4*mm), para("Seat status invariant", "H2x"), para("AVAILABLE has no hold or booking; HELD has a token and expiry but no booking; BOOKED has a booking and no active hold. A CHECK constraint enforces these combinations. UNIQUE(show_id, seat_id) prevents duplicate inventory; UNIQUE(show_seat_id) in booking_seats prevents selling the same inventory row twice.", "Bodyx"), PageBreak()]

story += [para("2. Normalization and indexes", "H1x"), para("1NF", "H2x"), para("Each field stores one value and repeating seat groups are represented as rows. A show references a movie and a screen; its seats live in show_seats, one row per seat.", "Bodyx"), para("2NF", "H2x"), para("Non-key values depend on the whole candidate key. In booking_seats, price_at_booking depends on the full (booking_id, show_seat_id) relationship, not only one component.", "Bodyx"), para("3NF and BCNF", "H2x"), para("Theatre attributes are stored only in theatres, screen labels only in screens, category names only in seat_categories, movie facts only in movies, and provider event facts only in payment_webhook_events. Determinants are candidate keys, and non-key attributes depend on a key, the whole key, and nothing but the key. price_at_booking intentionally snapshots the charged price for history.", "Bodyx"), para("Indexes for hot paths", "H2x")]
story.append(make_table([["Index", "Supports"],["shows(screen_id, starts_at_utc, show_id)","Range scan shows for each theatre screen on the requested date."],["show_seats(show_id, status, seat_id)","Find available seats for a show."],["show_seats(status, hold_expires_at_utc)","Find expired holds for bounded background sweeps."],["UNIQUE(show_id, seat_id)","Guarantee one inventory row per seat per show."],["UNIQUE(provider, provider_event_id)","Deduplicate payment webhook redelivery."]],[63*mm,107*mm]))
story += [Spacer(1,3*mm), para("For a theatre with multiple screens, the P2 query does a local-date time range on each screen. It leaves starts_at_utc unwrapped in the WHERE clause, allowing the composite index to serve the range. Validate plans with EXPLAIN ANALYZE at production-like scale.", "Bodyx"), PageBreak()]

story += [para("3. P2 - showtimes on a theatre date", "H1x"), para("The query returns one row per movie show for a selected theatre and local calendar date, including screen, language, format, and localized start/end timestamps. A half-open interval includes the local day start and excludes the next day's start.", "Bodyx"), para("Example", "H2x"), para("The sample data returns PVR Orion shows on 2026-12-01: The Last Monsoon at 09:00 (Audi 1), Orbit: Beyond at 12:30 (Audi 1), and Orbit: Beyond at 17:00 (IMAX), all Asia/Kolkata local time.", "Bodyx"), para("The complete executable query is included below and as sql/03_showtimes_by_theatre_date.sql. MySQL's named timezone tables must include the theatre's timezone.", "Bodyx"), PageBreak()]

story += [para("4. Concurrency and timed holds", "H1x"), para("Seat acquisition", "H2x"), para("Begin a short transaction, lock requested show_seats in ascending seat_id order with SELECT ... FOR UPDATE, and check each row is AVAILABLE or HELD with an expiry at or before UTC_TIMESTAMP(6). Update all requested rows to HELD using one random 128-bit hold token and a five-minute UTC expiry. Require all rows to update; otherwise roll back. Commit before calling payment services.", "Bodyx"), para("The InnoDB row lock is pessimistic: competing buyers for one seat wait and then observe the committed state. Stable lock ordering reduces deadlocks; retry deadlock victims with bounded backoff. A lost Redis key cannot release a seat because MySQL remains authoritative.", "Bodyx"), para("Redis and expiry", "H2x"), para("Redis may mirror each hold token with a TTL for fast lookups and expiry notifications. TTL is an optimization only. A worker scans the indexed SQL expiry column in batches and conditionally changes still-expired HELD rows to AVAILABLE. Confirmation verifies the current token and expiry in SQL, which fences out stale clients and delayed workers.", "Bodyx"), para("Payment webhook idempotency", "H2x"), para("A unique (provider, provider_event_id) row makes each webhook delivery process at most once. In one SQL transaction, insert or inspect the event, lock booking and seat rows, validate provider signature plus persisted amount/currency and hold ownership, write payment/booking/BOOKED seat state, and mark the event PROCESSED. A unique provider payment ID is a second guard. A late success after expiry must enter refund/failure handling and must not take a seat from another buyer.", "Bodyx"), para("Operational note", "H2x"), para("Do not call Redis, a queue, or a payment API while holding database locks. Publish notifications after commit, preferably from a transactional outbox. The schema provides the persistence and idempotency keys; service code must implement provider signature verification, retries, and refund policy.", "Bodyx"), PageBreak()]

sql_files=[("P1 - Executable DDL", ROOT/"sql"/"01_schema.sql"),("P1 - Sample entries", ROOT/"sql"/"02_sample_data.sql"),("P2 - Executable showtimes query", ROOT/"sql"/"03_showtimes_by_theatre_date.sql")]
for title,path in sql_files:
    story += [para(title,"H1x"), para(f"Source file: {path.relative_to(ROOT).as_posix()}","Smallx")]
    lines=path.read_text(encoding="utf-8").splitlines()
    code=Preformatted("\n".join(lines), ParagraphStyle("sql", fontName="Courier", fontSize=6.2, leading=7.5, textColor=INK, leftIndent=3, rightIndent=3, spaceAfter=0, borderColor=colors.HexColor("#D8E2E8"), borderWidth=0.4, borderPadding=5, backColor=colors.HexColor("#F7F9FA")))
    story.append(code)
    if path != sql_files[-1][1]: story.append(PageBreak())

doc=Report(OUT)
doc.build(story)
print(OUT)
