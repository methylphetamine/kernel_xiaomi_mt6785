#include <linux/double_click.h>
#include <linux/init.h>
#include <linux/kernel.h>

/*
 * Enabled by default: the Android touch HAL decides the runtime state through
 * its own double-tap mode (Touch_Doubletap_Mode / driver db_wakeup nodes), so
 * there is no POX-side switch to override it.
 */
static bool doubleclick = true;

void tp_enable_doubleclick(bool state)
{
	doubleclick = state;
}
EXPORT_SYMBOL_GPL(tp_enable_doubleclick);

bool is_tp_doubleclick_enable(void)
{
	return doubleclick;
}
EXPORT_SYMBOL_GPL(is_tp_doubleclick_enable);
