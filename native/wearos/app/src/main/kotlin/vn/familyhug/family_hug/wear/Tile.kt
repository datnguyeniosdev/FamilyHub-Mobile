package vn.familyhug.family_hug.wear

import androidx.concurrent.futures.CallbackToFutureAdapter
import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders.argb
import androidx.wear.protolayout.DimensionBuilders
import androidx.wear.protolayout.LayoutElementBuilders
import androidx.wear.protolayout.ModifiersBuilders
import androidx.wear.protolayout.ResourceBuilders
import androidx.wear.protolayout.TimelineBuilders
import androidx.wear.tiles.RequestBuilders
import androidx.wear.tiles.TileBuilders
import androidx.wear.tiles.TileService
import com.google.common.util.concurrent.ListenableFuture
import java.time.Instant

/** Check-in state + update time. No names, no question (safe on a locked watch). Tap opens the app. */
class FamilyTileService : TileService() {

    override fun onTileRequest(requestParams: RequestBuilders.TileRequest): ListenableFuture<TileBuilders.Tile> {
        PhoneLink.init(applicationContext)
        val g = glanceFor(PhoneLink.state.value, PhoneLink.check.value?.state, Instant.now())
        val stale = g.stale
        val open = ModifiersBuilders.Clickable.Builder()
            .setId("open")
            .setOnClick(
                ActionBuilders.LaunchAction.Builder().setAndroidActivity(
                    ActionBuilders.AndroidActivity.Builder()
                        .setPackageName(packageName).setClassName(MainActivity::class.java.name).build(),
                ).build(),
            ).build()

        val column = LayoutElementBuilders.Column.Builder()
            .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
            .addContent(text(g.long, 18f, LayoutElementBuilders.FONT_WEIGHT_BOLD, if (stale) WARNING else WHITE))
            .also { c -> g.title?.let { c.addContent(text(it, 13f, LayoutElementBuilders.FONT_WEIGHT_NORMAL, WHITE)) } }
            .build()
        val root = LayoutElementBuilders.Box.Builder()
            .setWidth(DimensionBuilders.expand()).setHeight(DimensionBuilders.expand())
            .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
            .setVerticalAlignment(LayoutElementBuilders.VERTICAL_ALIGN_CENTER)
            .setModifiers(ModifiersBuilders.Modifiers.Builder().setClickable(open).build())
            .addContent(column)
            .build()

        val tile = TileBuilders.Tile.Builder()
            .setResourcesVersion(RES_VERSION)
            .setFreshnessIntervalMillis(5 * 60_000L)
            .setTileTimeline(TimelineBuilders.Timeline.fromLayoutElement(root))
            .build()
        return CallbackToFutureAdapter.getFuture { c -> c.set(tile); "tile" }
    }

    override fun onTileResourcesRequest(requestParams: RequestBuilders.ResourcesRequest): ListenableFuture<ResourceBuilders.Resources> =
        CallbackToFutureAdapter.getFuture { c -> c.set(ResourceBuilders.Resources.Builder().setVersion(RES_VERSION).build()); "res" }

    private fun text(t: String, sp: Float, weight: Int, color: Int) =
        LayoutElementBuilders.Text.Builder()
            .setText(t).setMaxLines(2)
            .setFontStyle(
                LayoutElementBuilders.FontStyle.Builder()
                    .setSize(DimensionBuilders.sp(sp)).setWeight(weight).setColor(argb(color)).build(),
            ).build()

    private companion object {
        const val RES_VERSION = "1"
        val WHITE = 0xFFFFFFFF.toInt()
        val WARNING = 0xFFF6C85F.toInt()
    }
}
