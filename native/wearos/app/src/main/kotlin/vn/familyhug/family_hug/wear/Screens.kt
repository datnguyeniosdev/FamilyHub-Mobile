package vn.familyhug.family_hug.wear

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Call
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Warning
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.lazy.AutoCenteringParams
import androidx.wear.compose.foundation.lazy.ScalingLazyColumn
import androidx.wear.compose.material.Button
import androidx.wear.compose.material.ButtonDefaults
import androidx.wear.compose.material.Chip
import androidx.wear.compose.material.ChipDefaults
import androidx.wear.compose.material.Colors
import androidx.wear.compose.material.HorizontalPageIndicator
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.PageIndicatorState
import androidx.wear.compose.material.Scaffold
import androidx.wear.compose.material.Text
import androidx.wear.compose.material.TimeText
import kotlinx.coroutines.delay
import java.time.Instant

// Tokens shared with the phone app and the Android widgets. Flat, no gradients; weights 400/500/600/700 only.
private val Primary = Color(0xFF005B55)
private val Success = Color(0xFF28764F)
private val Emergency = Color(0xFFC92D2D)
private val Warning = Color(0xFFF6C85F) // always with Ink text
private val Ink = Color(0xFF202B28)
private val Neutral = Color(0xFF3B4744)
private val White = Color(0xFFFFFFFF)
private val Black = Color(0xFF000000)

private val BUTTON = 104.dp // the big button never changes size or position

@Composable
fun FamilyHugApp(ambient: Boolean) {
    val state by PhoneLink.state.collectAsState()
    val check by PhoneLink.check.collectAsState()
    val sos by PhoneLink.sos.collectAsState()
    val reachable by PhoneLink.reachable.collectAsState()
    val now by produceState(Instant.now()) { while (true) { delay(30_000); value = Instant.now() } }

    MaterialTheme(colors = Colors(primary = Primary, onPrimary = White, background = Black, onBackground = White, surface = Ink, onSurface = White, error = Emergency)) {
        val st = state
        val s = stringsFor(st?.lang)
        when {
            st == null -> MessageScreen(s.waiting, s, reachable, withRefresh = true)
            !st.signedIn -> MessageScreen(s.openOnPhone, s, reachable, withRefresh = false)
            else -> Paged(st, check, sos, reachable, s, now, hide = st.locked && ambient)
        }
    }
}

@Composable
private fun Paged(st: WatchState, check: CheckView?, sos: Sos, reachable: Boolean?, s: Strings, now: Instant, hide: Boolean) {
    val pages = if (st.seesFamily && st.family != null) 3 else 2
    val pager = rememberPagerState(pageCount = { pages })
    val indicator = remember(pager) {
        object : PageIndicatorState {
            override val pageOffset: Float get() = pager.currentPageOffsetFraction
            override val selectedPage: Int get() = pager.currentPage
            override val pageCount: Int get() = pager.pageCount
        }
    }
    val stale = st.isStale(now)
    Scaffold(
        timeText = { TimeText() },
        pageIndicator = { HorizontalPageIndicator(pageIndicatorState = indicator) },
    ) {
        HorizontalPager(state = pager, modifier = Modifier.fillMaxSize()) { page ->
            when (page) {
                0 -> CheckInScreen(st, check, stale, reachable, hide, s)
                1 -> HelpScreen(st.call, sos, hide, s)
                else -> FamilyOverviewScreen(st.family!!, stale, st, hide, s)
            }
        }
    }
}

// ---- Check-in ---------------------------------------------------------------------------------------------------

private class Look(val bg: Color, val fg: Color, val icon: ImageVector, val label: String, val status: String, val tappable: Boolean)

private fun look(v: CheckView?, ci: CheckIn?, s: Strings): Look = when (v?.state) {
    null -> Look(Neutral, White, Icons.Filled.Info, s.noRequest, "", false)
    CheckState.Pending -> Look(Primary, White, Icons.Filled.Favorite, ci?.actionLabel?.takeIf { it.isNotBlank() } ?: s.imOk, s.tapToConfirm, true)
    CheckState.Sending -> Look(Primary, White, Icons.Filled.Refresh, s.sending, s.sending, false) // static icon, no spinner
    CheckState.Confirmed -> Look(Success, White, Icons.Filled.Check, s.confirmed, s.confirmed + (ci?.confirmedAt?.let { " " + hhmm(it) } ?: ""), false)
    CheckState.AlreadyConfirmed -> Look(Success, White, Icons.Filled.Check, s.confirmed, s.alreadyConfirmed, false)
    CheckState.Queued -> Look(Warning, Ink, Icons.Filled.Info, s.waiting, s.waiting, false)
    CheckState.Failed -> Look(Warning, Ink, Icons.Filled.Warning, s.tryAgain, if (v.reason == "signedOut") s.openOnPhone else s.notReachable, true)
    CheckState.NotDue -> Look(Neutral, White, Icons.Filled.Info, s.notDue, ci?.dueLabel ?: s.notDue, false)
    CheckState.Expired -> Look(Neutral, White, Icons.Filled.Close, s.expired, s.expired, false)
}

@Composable
fun CheckInScreen(st: WatchState, check: CheckView?, stale: Boolean, reachable: Boolean?, hide: Boolean, s: Strings) {
    val ci = st.checkIn
    val lk = look(check, ci, s)
    val question = if (hide) "" else ci?.question.orEmpty()
    ScalingLazyColumn(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(4.dp),
        autoCentering = AutoCenteringParams(itemIndex = 1), // the button stays put whatever the other rows hold
    ) {
        item { // fixed-height slot: question (hidden when locked + ambient)
            Box(Modifier.height(30.dp).fillMaxWidth(0.7f), contentAlignment = Alignment.BottomCenter) {
                if (hide) Text(s.hidden, fontSize = 11.sp, color = White, textAlign = TextAlign.Center, maxLines = 1)
                else Text(question, fontSize = 11.sp, color = White, textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis)
            }
        }
        item { BigButton(lk.bg, lk.fg, lk.icon, lk.label, lk.tappable, onClick = PhoneLink::checkIn) }
        item {
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth(0.75f)) {
                Text(
                    lk.status, color = White, fontSize = 12.sp, fontWeight = FontWeight.W500, textAlign = TextAlign.Center,
                    modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite; contentDescription = lk.status },
                )
                if (reachable == false && check?.state != CheckState.Failed) {
                    Text(s.notReachable, color = White, fontSize = 11.sp, textAlign = TextAlign.Center)
                }
                if (stale) StaleBadge(st, s)
            }
        }
        val next = st.next
        if (next?.time != null) item {
            Text(
                s.next(next.time) + if (hide || next.question == null) "" else " " + next.question,
                color = White, fontSize = 11.sp, textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.fillMaxWidth(0.7f),
            )
        }
    }
}

@Composable
private fun StaleBadge(st: WatchState, s: Strings) {
    val text = st.updatedAt?.let { s.staleAt(hhmm(it)) } ?: s.stale
    Text(
        text, color = Ink, fontSize = 11.sp, fontWeight = FontWeight.W600, textAlign = TextAlign.Center,
        modifier = Modifier.padding(top = 4.dp).background(Warning, RoundedCornerShape(8.dp)).padding(horizontal = 8.dp, vertical = 3.dp)
            .semantics { contentDescription = text },
    )
}

@Composable
private fun BigButton(bg: Color, fg: Color, icon: ImageVector, label: String, enabled: Boolean, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = Modifier.size(BUTTON).semantics { contentDescription = label },
        colors = ButtonDefaults.buttonColors(backgroundColor = bg, contentColor = fg, disabledBackgroundColor = bg, disabledContentColor = fg),
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center, modifier = Modifier.padding(horizontal = 6.dp)) {
            Icon(icon, contentDescription = null, modifier = Modifier.size(28.dp))
            Text(label, color = fg, fontSize = 14.sp, fontWeight = FontWeight.W700, textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
    }
}

// ---- Help (SOS) -------------------------------------------------------------------------------------------------

@Composable
fun HelpScreen(call: CallInfo?, sos: Sos, hide: Boolean, s: Strings) {
    val (bg, icon, label, status) = when (sos.state) {
        SosState.Idle -> Quad(Emergency, Icons.Filled.Warning, s.needHelp, s.sosIdle)
        SosState.Sending -> Quad(Emergency, Icons.Filled.Refresh, s.sending, s.sending)
        SosState.Sent -> Quad(Success, Icons.Filled.Check, s.sent, s.helpSent)
        SosState.Failed -> Quad(Emergency, Icons.Filled.Refresh, s.tryAgain, if (sos.reason == "signedOut") s.openOnPhone else s.couldNotSend)
    }
    val tappable = sos.state == SosState.Idle || sos.state == SosState.Failed
    ScalingLazyColumn(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(4.dp),
        autoCentering = AutoCenteringParams(itemIndex = 0),
    ) {
        item { BigButton(bg, White, icon, label, tappable, onClick = PhoneLink::sos) }
        item {
            Text(
                status, color = White, fontSize = 12.sp, fontWeight = FontWeight.W500, textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth(0.75f).semantics { liveRegion = LiveRegionMode.Polite; contentDescription = status },
            )
        }
        if (sos.state == SosState.Failed && call != null) item { CallButton(call, hide, s) }
    }
}

private data class Quad(val bg: Color, val icon: ImageVector, val label: String, val status: String)

/** Opens the dialer with the number. Never claims a call connected. */
@Composable
fun CallButton(call: CallInfo, hide: Boolean, s: Strings) {
    val number = call.phone.filter { it.isDigit() || it == '+' || it == '*' || it == '#' }
    if (hide || number.isEmpty()) return
    val ctx = LocalContext.current
    var failed by remember { mutableStateOf(false) }
    val label = call.name?.let { s.callName(it) } ?: s.call
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Chip(
            onClick = {
                try {
                    ctx.startActivity(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", number, null)))
                } catch (e: ActivityNotFoundException) {
                    failed = true
                }
            },
            label = { Text(label, fontWeight = FontWeight.W600, maxLines = 1, overflow = TextOverflow.Ellipsis) },
            icon = { Icon(Icons.Filled.Call, contentDescription = null) },
            colors = ChipDefaults.primaryChipColors(backgroundColor = Primary, contentColor = White),
            modifier = Modifier.fillMaxWidth(0.85f).semantics { contentDescription = label },
        )
        if (failed) Text(s.cannotDial, color = White, fontSize = 11.sp, textAlign = TextAlign.Center, modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite })
    }
}

// ---- Family overview (side roles only) --------------------------------------------------------------------------

@Composable
fun FamilyOverviewScreen(f: FamilyCounts, stale: Boolean, st: WatchState, hide: Boolean, s: Strings) {
    val total = maxOf(f.total, 1)
    val light = Color(0xFF8CD5A7); val bad = Color(0xFFFFB4AB)
    Column(
        Modifier.fillMaxSize().padding(horizontal = 24.dp, vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center,
    ) {
        if (stale) StaleBadge(st, s)
        Text("${f.confirmed}/${f.total}", color = White, fontSize = 40.sp, fontWeight = FontWeight.W700, maxLines = 1)
        Text(s.done, color = White, fontSize = 11.sp)
        Row(
            Modifier.fillMaxWidth().padding(vertical = 6.dp).height(8.dp).background(Neutral, RoundedCornerShape(4.dp))
                .semantics(mergeDescendants = true) { contentDescription = s.barLabel(f.confirmed, f.pending, f.overdue, f.total) },
            horizontalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            for ((n, c) in listOf(f.confirmed to light, f.pending to Warning, f.overdue to bad))
                if (n > 0) Box(Modifier.weight(n.toFloat() / total).fillMaxHeight().background(c, RoundedCornerShape(4.dp)))
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            val over = f.overdue > 0
            Icon(if (over) Icons.Filled.Warning else Icons.Filled.Check, null, tint = if (over) bad else light, modifier = Modifier.size(16.dp))
            Text(if (over) s.overdueCount(f.overdue) else s.nobodyOverdue, color = if (over) bad else light, fontSize = 12.sp, fontWeight = FontWeight.W600, maxLines = 1)
        }
        val w = f.worst
        if (!hide && w?.name != null)
            Text("${w.name} · ${s.duration(w.overdueMinutes)}", color = White, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

// ---- No data / signed out ---------------------------------------------------------------------------------------

@Composable
private fun MessageScreen(message: String, s: Strings, reachable: Boolean?, withRefresh: Boolean) {
    ScalingLazyColumn(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
        autoCentering = AutoCenteringParams(itemIndex = 0),
    ) {
        item {
            Text(
                message, color = White, fontSize = 16.sp, fontWeight = FontWeight.W600, textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth(0.8f).semantics { liveRegion = LiveRegionMode.Polite },
            )
        }
        if (reachable == false) item { Text(s.notReachable, color = White, fontSize = 12.sp, textAlign = TextAlign.Center) }
        if (withRefresh) item {
            Chip(
                onClick = PhoneLink::refresh,
                label = { Text(s.refresh, fontWeight = FontWeight.W600) },
                icon = { Icon(Icons.Filled.Refresh, contentDescription = null) },
                colors = ChipDefaults.primaryChipColors(backgroundColor = Primary, contentColor = White),
                modifier = Modifier.fillMaxWidth(0.85f),
            )
        }
    }
}
